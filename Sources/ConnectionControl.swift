import SwiftUI

struct ConnectionControl: View {
    let monitor: Monitor
    let flow: Flow
    @Binding var pending: Rule?
    @Binding var showingRules: Bool

    var body: some View {
        let rule = Rule(flow)
        if monitor.rules.contains(where: { $0.local == nil && $0.matches(flow) }) {
            Button("All apps") { showingRules = true }
                .buttonStyle(.link)
                .help("An existing rule blocks this endpoint for all apps. Open Rules to remove it.")
        } else {
            Toggle("Block", isOn: Binding(get: {
                monitor.rules.contains(rule)
            }, set: { block in
                if block {
                    pending = rule
                } else {
                    monitor.setRules(monitor.rules.filter { $0 != rule })
                }
            }))
            .labelsHidden()
            .toggleStyle(.switch)
            .controlSize(.small)
            .tint(.red)
            .disabled(monitor.busy)
            .accessibilityLabel("Block \(flow.transport.rawValue.uppercased()) from \(flow.local.description) to \(flow.remote.description)")
            .help("Block only this connection. A reconnect can use another port.")
        }
    }
}
