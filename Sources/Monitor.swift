import SwiftUI

@MainActor
@Observable
final class Monitor {
    let appFilter = AppFilter()
    @ObservationIgnored weak var compactList: CompactList?
    private(set) var connections: [Connection] = [] {
        didSet { compactList?.update(connections) }
    }
    private(set) var history: [Traffic] = []
    private(set) var session = Traffic()
    private(set) var rules: [Rule] = []
    private(set) var busy = false
    private(set) var failure: String?
    var ruleError: String?
    private(set) var current = Traffic()

    init() {
        reloadRules()
        Task { [weak self] in
            let sampler = Sampler()
            while let self {
                do {
                    let connections = try await sampler.sample()
                    if self.connections != connections { self.connections = connections }
                    if self.failure != nil { self.failure = nil }
                    let rate = connections.reduce(Traffic()) { $0 + $1.rate }
                    if self.current != rate { self.current = rate }
                    let delta = connections.reduce(Traffic()) { $0 + $1.transferred }
                    if delta != Traffic() { self.session = self.session + delta }
                    if self.history.count == 60 { self.history.removeFirst() }
                    self.history.append(rate)
                } catch {
                    self.connections = []
                    self.current = Traffic()
                    self.history = []
                    self.failure = error.localizedDescription
                    do { try await Task.sleep(for: .seconds(2)) } catch { return }
                }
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
