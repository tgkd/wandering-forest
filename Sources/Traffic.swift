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

struct Connection: Identifiable, Sendable {
    struct ID: Hashable, Sendable {
        let pid: Int32
        let flow: Flow
    }

    let id: ID
    let name: String
    let totals: Traffic
    var rate = Traffic()
    var flow: Flow { id.flow }
}

enum Snapshot {
    static func parse(_ csv: String) throws -> [Connection] {
        var rows = csv.split(whereSeparator: \.isNewline).makeIterator()
        guard let header = rows.next(), header.hasPrefix(",state,bytes_in,bytes_out") else {
            throw MonitorError("Unexpected output from nettop.")
        }
        var owner: (name: String, pid: Int32)?
        var seen = Set<Connection.ID>()
        var connections = [Connection]()
        while let row = rows.next() {
            var fields = row.split(separator: ",", omittingEmptySubsequences: false)
            if fields.last == "" { fields.removeLast() }
            guard fields.count >= 4 else { owner = nil; continue }
            let label = fields.dropLast(3).joined(separator: ",").trimmingCharacters(in: .whitespaces)
            if let flow = Flow(label) {
                guard let owner, flow.transport == .udp || fields[fields.count - 3] == "Established",
                      let down = Int64(fields[fields.count - 2]), let up = Int64(fields[fields.count - 1]),
                      down >= 0, up >= 0 else { continue }
                let id = Connection.ID(pid: owner.pid, flow: flow)
                if seen.insert(id).inserted {
                    connections.append(Connection(id: id, name: owner.name, totals: Traffic(received: down, sent: up)))
                }
            } else if !label.contains("<->") {
                owner = nil
                if let dot = label.lastIndex(of: "."), let pid = Int32(label[label.index(after: dot)...]) {
                    owner = (String(label[..<dot]), pid)
                }
            }
        }
        return connections.sorted { ($0.name, $0.id.pid, $0.flow.remote.description, $0.flow.local.port, $0.flow.transport.rawValue)
            < ($1.name, $1.id.pid, $1.flow.remote.description, $1.flow.local.port, $1.flow.transport.rawValue) }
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
    private var previous = [Connection.ID: Traffic]()
    private var lastTime: ContinuousClock.Instant?

    func sample() throws -> [Connection] {
        let csv = try Command.run("/usr/bin/nettop", ["-n", "-x", "-L", "1", "-J", "state,bytes_in,bytes_out"])
        var connections = try Snapshot.parse(csv)
        let now = ContinuousClock.now
        let duration = (lastTime ?? now).duration(to: now).components
        let seconds = Double(duration.seconds) + Double(duration.attoseconds) / 1e18
        for i in connections.indices {
            if let old = previous[connections[i].id], seconds < 5 {
                connections[i].rate = connections[i].totals.rate(since: old, seconds: seconds)
            }
        }
        previous = Dictionary(uniqueKeysWithValues: connections.map { ($0.id, $0.totals) })
        lastTime = now
        return connections
    }
}
