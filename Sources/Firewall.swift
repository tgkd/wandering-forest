import Foundation

struct Rule: Identifiable, Hashable, Sendable {
    let transport: Transport
    let local: Endpoint?
    let remote: Endpoint

    init(_ flow: Flow, includeReconnects: Bool = false) {
        transport = flow.transport
        local = includeReconnects ? nil : flow.local
        remote = flow.remote
    }

    init?(_ record: String) {
        let fields = record.components(separatedBy: " ")
        guard fields.count == 4, let transport = Transport(rawValue: fields[0]),
              fields[1] == "4" || fields[1] == "6",
              let remote = Endpoint(fields[3], ipv6: fields[1] == "6") else { return nil }
        self.transport = transport
        self.remote = remote
        if fields[2] == "*" {
            local = nil
        } else {
            guard let endpoint = Endpoint(fields[2], ipv6: remote.ipv6) else { return nil }
            local = endpoint
        }
    }

    var id: String {
        [transport.rawValue, remote.ipv6 ? "6" : "4", local?.raw ?? "*", remote.raw].joined(separator: " ")
    }

    var filter: String {
        let family = remote.ipv6 ? "inet6" : "inet"
        let proto = "\(family) proto \(transport.rawValue)"
        let source = local.map { "\($0.host) port = \($0.port)" } ?? "any"
        let peer = "\(remote.host) port = \(remote.port)"
        return """
        block drop out quick \(proto) from \(source) to \(peer)
        block drop in quick \(proto) from \(peer) to \(source)
        """
    }

    func matches(_ flow: Flow) -> Bool {
        transport == flow.transport && remote == flow.remote && (local == nil || local == flow.local)
    }
}

enum Firewall {
    static let directory: String = {
        var bytes = [CChar](repeating: 0, count: 37)
        var length = bytes.count
        let result = sysctlbyname("kern.bootsessionuuid", &bytes, &length, nil, 0)
        let boot = result == 0 ? UUID(uuidString: String(decoding: bytes.prefix(36).map(UInt8.init(bitPattern:)), as: UTF8.self)) : nil
        return "/private/var/run/wandering-forest.\(getuid()).\(boot?.uuidString ?? "current")"
    }()
    static let anchor = "com.apple/250.WanderingForest.\(getuid())"

    static func read() throws -> [Rule] {
        let path = directory + "/rules"
        guard FileManager.default.fileExists(atPath: path) else { return [] }
        let records = try String(contentsOfFile: path, encoding: .utf8).split(separator: "\n")
        return try records.map {
            guard let rule = Rule(String($0)) else { throw MonitorError("Cannot read the saved firewall rules.") }
            return rule
        }
    }

    static func script(for rules: [Rule]) -> String {
        let filters = rules.map(\.filter).joined(separator: "\n")
        let records = rules.map(\.id).joined(separator: "\n")
        return """
        set -eu
        umask 077
        dir=\(directory)
        anchor=\(anchor)
        if [ ! -d "$dir" ]; then /bin/mkdir -m 711 "$dir"; fi
        cd "$dir"
        /bin/mkdir lock || { echo 'Another change is in progress.' >&2; exit 1; }
        trap '/bin/rm -f lock/rules; /bin/rmdir lock' EXIT
        /usr/bin/printf '%s' '\(records)' > lock/rules
        /bin/chmod 400 lock/rules
        /usr/sbin/chown \(getuid()) lock/rules
        apply() {
            /usr/bin/printf '%s\\n' '\(filters)' | /sbin/pfctl -a "$anchor" -f -
        }
        if [ -s lock/rules ]; then
            /sbin/pfctl -sr | /usr/bin/grep -Fq 'anchor "com.apple/*"' || {
                echo 'The active PF configuration does not include the macOS wildcard anchor.' >&2
                exit 1
            }
            if [ ! -s token ]; then
                result=$(/sbin/pfctl -E 2>&1) || { echo "$result" >&2; exit 1; }
                ref=$(/usr/bin/printf '%s\\n' "$result" | /usr/bin/awk '/Token/ {print $NF}')
                case "$ref" in ''|*[!0-9]*) echo 'Missing PF reference token.' >&2; exit 1;; esac
                /usr/bin/printf '%s' "$ref" > token
                if ! apply; then
                    /sbin/pfctl -X "$ref" && /bin/rm -f token
                    exit 1
                fi
            else
                apply
            fi
        else
            /sbin/pfctl -a "$anchor" -F rules
            if [ -s token ]; then
                /sbin/pfctl -X "$(/bin/cat token)"
                /bin/rm -f token
            fi
        fi
        /bin/mv -f lock/rules rules
        """
    }

    static func apply(_ rules: [Rule]) throws {
        let authorize = """
        on run argumentsList
            do shell script (item 1 of argumentsList) with administrator privileges
        end run
        """
        _ = try Command.run("/usr/bin/osascript", ["-e", authorize, script(for: rules)])
    }
}
