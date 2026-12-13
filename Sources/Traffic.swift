import Foundation
import Darwin

enum Transport: String, Hashable, Sendable {
    case tcp, udp
}

struct Endpoint: Hashable, Sendable, CustomStringConvertible {
    let host: String
    let port: UInt16
    let ipv6: Bool

    init?(_ text: String, ipv6: Bool) {
        guard let separator = text.lastIndex(of: ipv6 ? "." : ":"),
              let number = UInt16(text[text.index(after: separator)...]), number > 0 else { return nil }
        let host = String(text[..<separator])
        let parts = host.components(separatedBy: "%")
        guard host.utf8.allSatisfy({ $0 > 32 && $0 < 127 }) else { return nil }
        if ipv6 {
            var ip = in6_addr()
            guard inet_pton(AF_INET6, parts[0], &ip) == 1, parts.count <= 2 else { return nil }
            if parts.count == 2 {
                let scope = parts[1]
                guard !scope.isEmpty, scope.utf8.count < IFNAMSIZ,
                      scope.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_") }) else { return nil }
            }
        } else {
            var ip = in_addr()
            guard inet_pton(AF_INET, host, &ip) == 1 else { return nil }
        }
        self.host = host
        self.port = number
        self.ipv6 = ipv6
    }

    var description: String { ipv6 ? "[\(host)]:\(port)" : "\(host):\(port)" }
    var raw: String { host + (ipv6 ? "." : ":") + String(port) }
}

struct Flow: Hashable, Sendable {
    let transport: Transport
    let local: Endpoint
    let remote: Endpoint

    init?(_ text: String) {
        let parts = text.components(separatedBy: " ")
        guard parts.count == 2, parts[0].count == 4,
              let transport = Transport(rawValue: String(parts[0].prefix(3))),
              let family = parts[0].last, family == "4" || family == "6" else { return nil }
        let ends = parts[1].components(separatedBy: "<->")
        guard ends.count == 2,
              let local = Endpoint(ends[0], ipv6: family == "6"),
              let remote = Endpoint(ends[1], ipv6: family == "6") else { return nil }
        self.transport = transport
        self.local = local
        self.remote = remote
    }
}

struct Traffic: Equatable, Sendable {
    var received: Int64 = 0
    var sent: Int64 = 0

    func rate(since previous: Traffic, seconds: Double) -> Traffic {
        func speed(_ delta: Int64) -> Int64 {
            Int64((Double(max(0, delta)) / max(0.1, seconds)).rounded())
        }
        return Traffic(received: speed(received - previous.received), sent: speed(sent - previous.sent))
    }
}

struct Connection: Identifiable, Equatable, Sendable {
    struct ID: Hashable, Sendable {
        let pid: Int32
        let flow: Flow
    }

    let id: ID
    let name: String
    let totals: Traffic
    let interface: String
    var path: String?
    var firstSeen = Date()
    var transferred = Traffic()
    var rate = Traffic()
    var flow: Flow { id.flow }
}

struct Snapshot {
    static let header = ",interface,state,bytes_in,bytes_out"
    private var flows = [String: Flow]()

    static func parse(_ csv: String) throws -> [Connection] {
        var snapshot = Snapshot()
        return try snapshot.update(csv)
    }

    mutating func update(_ csv: String) throws -> [Connection] {
        var rows = csv.split(whereSeparator: \.isNewline).makeIterator()
        guard let header = rows.next(), header.hasPrefix(Self.header) else {
            throw MonitorError("Unexpected output from nettop.")
        }
        var owner: (name: String, pid: Int32)?
        var seen = Set<Connection.ID>()
        var connections = [Connection]()
        var active = [String: Flow]()
        while let row = rows.next() {
            if row.utf8.contains(UInt8(ascii: "*")) && row.contains("<->") { continue }
            var fields = row.split(separator: ",", omittingEmptySubsequences: false)
            if fields.last == "" { fields.removeLast() }
            guard fields.count >= 5 else { owner = nil; continue }
            let label = fields.count == 5 ? String(fields[0]) : fields.dropLast(4).joined(separator: ",")
            if label.contains("<->") {
                guard let owner, let flow = flows[label] ?? Flow(label),
                      flow.transport == .udp || fields[fields.count - 3] == "Established",
                      let down = Int64(fields[fields.count - 2]), let up = Int64(fields[fields.count - 1]),
                      down >= 0, up >= 0 else { continue }
                let id = Connection.ID(pid: owner.pid, flow: flow)
                active[label] = flow
                if seen.insert(id).inserted {
                    connections.append(Connection(id: id, name: owner.name, totals: Traffic(received: down, sent: up),
                                                  interface: String(fields[fields.count - 4])))
                }
            } else {
                owner = nil
                if let dot = label.lastIndex(of: "."), let pid = Int32(label[label.index(after: dot)...]) {
                    owner = (String(label[..<dot]), pid)
                }
            }
        }
        flows = active
        return connections.sorted { ($0.name, $0.id.pid, $0.flow.remote.host, $0.flow.remote.port, $0.flow.local.port, $0.flow.transport.rawValue)
            < ($1.name, $1.id.pid, $1.flow.remote.host, $1.flow.remote.port, $1.flow.local.port, $1.flow.transport.rawValue) }
    }
}

struct MonitorError: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}

enum Command {
    static func run(_ path: String, _ arguments: [String]) throws -> String {
        let process = Process()
        let pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        process.standardOutput = pipe
        process.standardError = pipe
        try process.run()
        let output = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            throw MonitorError(output.isEmpty ? "Could not run \(path)." : output)
        }
        return output
    }
}

actor Sampler {
    private var stream: NetworkStream?
    private var snapshot = Snapshot()
    private var previous = [Connection.ID: Connection]()
    private var lastTime: ContinuousClock.Instant?

    func sample() async throws -> [Connection] {
        var connections: [Connection]
        do {
            let source = try stream ?? NetworkStream()
            stream = source
            let csv = try await source.next()
            connections = try snapshot.update(csv)
        } catch {
            stream = nil
            lastTime = nil
            throw error
        }
        let now = ContinuousClock.now
        let duration = (lastTime ?? now).duration(to: now).components
        let seconds = Double(duration.seconds) + Double(duration.attoseconds) / 1e18
        var paths = [Int32: String]()
        for i in connections.indices {
            let row = connections[i]
            let old = previous[row.id]
            let pid = row.id.pid
            if paths[pid] == nil {
                paths[pid] = old?.path ?? Self.executable(pid)
            }
            connections[i].path = paths[pid]
            if let old, old.name == row.name, row.totals.sent >= old.totals.sent,
               row.totals.received >= old.totals.received {
                connections[i].firstSeen = old.firstSeen
                connections[i].transferred = Traffic(received: row.totals.received - old.totals.received,
                                                      sent: row.totals.sent - old.totals.sent)
            } else if lastTime != nil && seconds < 5 {
                connections[i].transferred = row.totals
            }
            if seconds > 0 && seconds < 5 {
                connections[i].rate = connections[i].transferred.rate(since: Traffic(), seconds: seconds)
            }
        }
        previous = Dictionary(uniqueKeysWithValues: connections.map { ($0.id, $0) })
        lastTime = now
        return connections
    }

    private static func executable(_ pid: Int32) -> String? {
        var buffer = [UInt8](repeating: 0, count: 4096)
        let count = proc_pidpath(pid, &buffer, UInt32(buffer.count))
        guard count > 0 else { return nil }
        return String(decoding: buffer.prefix(Int(count)), as: UTF8.self)
    }
}

extension Traffic {
    static func + (lhs: Traffic, rhs: Traffic) -> Traffic {
        Traffic(received: lhs.received + rhs.received, sent: lhs.sent + rhs.sent)
    }

    var menuLabel: String {
        "↑ \(Self.short(sent))  ↓ \(Self.short(received))"
    }

    static func short(_ bytes: Int64) -> String {
        var value = Double(bytes)
        var unit = 0
        let units = ["B", "KB", "MB", "GB", "TB"]
        while value >= 999.5 && unit < units.count - 1 {
            value /= 1000
            unit += 1
        }
        let digits = unit > 0 && value < 10 ? 1 : 0
        return value.formatted(.number.precision(.fractionLength(0...digits))) + units[unit]
    }
}

extension Connection {
    var applicationPath: String? {
        guard let path, let end = path.range(of: ".app/") else { return nil }
        return String(path[..<end.upperBound].dropLast())
    }

    var appName: String {
        guard let applicationPath else { return process }
        return URL(filePath: applicationPath).deletingPathExtension().lastPathComponent
    }

    var process: String { path.map { URL(filePath: $0).lastPathComponent } ?? name }
    var groupID: String { applicationPath ?? path ?? "\(name).\(id.pid)" }
    var remoteAddress: String { flow.remote.description }
    var kind: String { flow.transport.rawValue.uppercased() }

    func matches(_ query: String) -> Bool {
        query.isEmpty || "\(appName) \(name) \(process) \(id.pid) \(kind) \(flow.local) \(flow.remote) \(interface) \(path ?? "")"
            .localizedCaseInsensitiveContains(query)
    }
}

struct AppGroup: Identifiable {
    let id: String
    let name: String
    let items: [Connection]
    let rate: Traffic

    static func group(_ items: [Connection]) -> [AppGroup] {
        Dictionary(grouping: items, by: \.groupID).compactMap { key, rows in
            guard let first = rows.first else { return nil }
            return AppGroup(id: key, name: first.appName, items: rows,
                            rate: rows.reduce(Traffic()) { $0 + $1.rate })
        }.sorted { lhs, rhs in
            if lhs.name == rhs.name { return lhs.id < rhs.id }
            return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }
    }
}
