import NetworkExtension
import SystemExtensions
import Observation

@Observable
@MainActor
final class AppFilter: NSObject, @preconcurrency OSSystemExtensionRequestDelegate {
    private let identifier = (Bundle.main.bundleIdentifier ?? "local.wanderingforest.monitor") + ".filter"
    private let manager = NEFilterManager.shared()
    private var activation: CheckedContinuation<Void, Error>?
    private var activated = false
    private(set) var paths = [String]()
    private(set) var enabled = false
    private(set) var busy = false
    private(set) var needsApproval = false
    var failure: String?

    func reload() {
        guard !busy else { return }
        busy = true
        Task {
            defer { busy = false }
            do { try await load() }
            catch { failure = error.localizedDescription }
        }
    }

    private func load() async throws {
        try await manager.loadFromPreferences()
        let config = manager.providerConfiguration
        guard config == nil || config?.filterDataProviderBundleIdentifier == identifier else {
            throw MonitorError("The saved filter belongs to a different provider.")
        }
        paths = config?.vendorConfiguration?[AppPolicy.key] as? [String] ?? []
        enabled = manager.isEnabled
    }

    func set(_ path: String, blocked: Bool) {
        guard !busy, path.hasPrefix("/") else { return }
        busy = true
        Task {
            defer { busy = false }
            do {
                if blocked && !activated {
                    try await activate()
                    activated = true
                }
                try await load()
                var next = Set(paths)
                if blocked { next.insert(path) } else { next.remove(path) }
                let config = NEFilterProviderConfiguration()
                config.filterSockets = true
                config.filterDataProviderBundleIdentifier = identifier
                config.vendorConfiguration = [AppPolicy.key: next.sorted()]
                manager.providerConfiguration = config
                manager.localizedDescription = "Wandering Forest"
                manager.isEnabled = !next.isEmpty && (enabled || blocked)
                try await manager.saveToPreferences()
                try await load()
            } catch {
                failure = error.localizedDescription
                try? await load()
            }
        }
    }

    private func activate() async throws {
        try await withCheckedThrowingContinuation { continuation in
            activation = continuation
            let request = OSSystemExtensionRequest.activationRequest(forExtensionWithIdentifier: identifier, queue: .main)
            request.delegate = self
            OSSystemExtensionManager.shared.submitRequest(request)
        }
    }

    func requestNeedsUserApproval(_ request: OSSystemExtensionRequest) {
        needsApproval = true
    }

    func request(_ request: OSSystemExtensionRequest, actionForReplacingExtension existing: OSSystemExtensionProperties,
                 withExtension ext: OSSystemExtensionProperties) -> OSSystemExtensionRequest.ReplacementAction {
        .replace
    }

    func request(_ request: OSSystemExtensionRequest, didFinishWithResult result: OSSystemExtensionRequest.Result) {
        needsApproval = false
        if result == .completed { activation?.resume() }
        else { activation?.resume(throwing: MonitorError("Restart your Mac, then turn on the app block again.")) }
        activation = nil
    }

    func request(_ request: OSSystemExtensionRequest, didFailWithError error: Error) {
        needsApproval = false
        activation?.resume(throwing: error)
        activation = nil
    }
}
