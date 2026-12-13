import SwiftUI

@MainActor
@Observable
final class Monitor {
    private(set) var connections: [Connection] = []
    private(set) var history: [Traffic] = []
    private(set) var rules: [Rule] = []
    private(set) var busy = false
    private(set) var failure: String?
    var ruleError: String?
    var current: Traffic { history.last ?? Traffic() }

    init() {
        reloadRules()
        Task { [weak self] in
            let sampler = Sampler()
            while let self {
                do {
                    let connections = try await sampler.sample()
                    self.connections = connections
                    self.failure = nil
                    let rate = connections.reduce(into: Traffic()) { sum, connection in
                        sum.received += connection.rate.received
                        sum.sent += connection.rate.sent
                    }
                    self.history = Array(self.history.suffix(59)) + [rate]
                } catch {
                    self.connections = []
                    self.history = []
                    self.failure = error.localizedDescription
                }
                do { try await Task.sleep(for: .seconds(1)) } catch { return }
            }
        }
    }

    func reloadRules() {
        do { rules = try Firewall.read() }
        catch { ruleError = error.localizedDescription }
    }

    func setRules(_ next: [Rule]) {
        guard !busy else { return }
        busy = true
        Task {
            defer { busy = false }
            do {
                try await Task.detached { try Firewall.apply(next) }.value
            } catch {
                if !error.localizedDescription.contains("(-128)") {
                    ruleError = error.localizedDescription
                }
            }
            reloadRules()
        }
    }
}

func speed(_ bytes: Int64) -> String {
    if bytes == 0 { return "0 B/s" }
    return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .decimal) + "/s"
}
