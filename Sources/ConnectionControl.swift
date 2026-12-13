import SwiftUI

struct ConnectionControl: View {
    let monitor: Monitor
    let flow: Flow
    @Binding var pending: Rule?
    @Binding var showingRules: Bool

    var body: some View {
        if monitor.rules.contains(where: { $0.matches(flow) }) {
            Button("View rules") { showingRules = true }.buttonStyle(.link)
        } else {
            Menu("Block") {
                Button("This connection…") { pending = Rule(flow) }
                Button("Endpoint for all apps…") { pending = Rule(flow, includeReconnects: true) }
            }
            .controlSize(.small)
            .disabled(monitor.busy)
        }
    }
}
