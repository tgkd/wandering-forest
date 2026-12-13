import NetworkExtension

final class FilterProvider: NEFilterDataProvider {
    override func startFilter(completionHandler: @escaping @Sendable (Error?) -> Void) {
        apply(NEFilterSettings(rules: [], defaultAction: .filterData), completionHandler: completionHandler)
    }

    override func handleNewFlow(_ flow: NEFilterFlow) -> NEFilterNewFlowVerdict {
        guard let paths = filterConfiguration.vendorConfiguration?[AppPolicy.key] as? [String],
              !paths.isEmpty else { return .allow() }
        for data in [flow.sourceAppAuditToken, flow.sourceProcessAuditToken].compactMap({ $0 }) {
            guard data.count == MemoryLayout<audit_token_t>.size else { continue }
            var token = data.withUnsafeBytes { $0.loadUnaligned(as: audit_token_t.self) }
            var buffer = [UInt8](repeating: 0, count: 4096)
            let length = proc_pidpath_audittoken(&token, &buffer, UInt32(buffer.count))
            guard length > 0 else { continue }
            let path = String(decoding: buffer.prefix(Int(length)), as: UTF8.self)
            if AppPolicy.blocks(paths, executable: path) { return .drop() }
        }
        return .allow()
    }
}
