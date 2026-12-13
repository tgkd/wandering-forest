import SwiftUI

struct ActivityView: View {
    let monitor: Monitor
    @State private var search = ""
    @State private var showingRules = false
    @State private var pending: Rule?

    private var filtered: [Connection] {
        guard !search.isEmpty else { return monitor.connections }
        return monitor.connections.filter {
            "\($0.name) \($0.id.pid) \($0.flow.transport.rawValue) \($0.flow.local) \($0.flow.remote)"
                .localizedCaseInsensitiveContains(search)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            RateChart(history: monitor.history)
            Divider()
            HStack {
                Picker("View", selection: $showingRules) {
                    Text("Live · \(monitor.connections.count)").tag(false)
                    Text("Rules · \(monitor.rules.count)").tag(true)
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .fixedSize()
                Spacer()
                if monitor.busy { ProgressView().controlSize(.small) }
                if !showingRules {
                    TextField("Filter by app, address or port", text: $search)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 220)
                        .accessibilityLabel("Filter connections")
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            if showingRules {
                rulesTable
            } else {
                connectionsTable
            }
            Divider()
            HStack {
                Circle().fill(monitor.failure == nil ? Color.green : .orange).frame(width: 7, height: 7)
                Text(monitor.failure == nil ? "Monitoring" : "Retrying")
                Spacer()
                Text(showingRules ? "Rules stay active until removed or until restart." : "Connected TCP and UDP · Updates every second")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 16)
            .padding(.vertical, 9)
        }
        .frame(minWidth: 840, minHeight: 410)
        .onAppear { monitor.reloadRules() }
        .alert("Block \(pending?.transport.rawValue.uppercased() ?? "") traffic?",
               isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }),
               presenting: pending) { rule in
            Button("Block", role: .destructive) { monitor.setRules(monitor.rules + [rule]) }
            Button("Cancel", role: .cancel) {}
        } message: { rule in
            let scope = rule.local.map { "Only traffic between \($0) and \(rule.remote) will match. A reconnect can use a new local port." }
                ?? "This affects all apps on this Mac that use \(rule.remote), including reconnects."
            Text("\(scope)\n\nExisting PF states may continue. The rule stays until you remove it or restart your Mac. Administrator approval is required.")
        }
        .alert("Firewall error", isPresented: Binding(get: { monitor.ruleError != nil }, set: { if !$0 { monitor.ruleError = nil } })) {
            Button("OK") {}
        } message: {
            Text(monitor.ruleError ?? "")
        }
    }

    private var connectionsTable: some View {
        let rows = filtered
        return Table(rows) {
            TableColumn("Process") { item in
                HStack {
                    if let icon = NSRunningApplication(processIdentifier: item.id.pid)?.icon {
                        Image(nsImage: icon).resizable().frame(width: 20, height: 20)
                    } else {
                        Image(systemName: "terminal").foregroundStyle(.secondary).frame(width: 20)
                    }
                    Text(item.name).lineLimit(1)
                }.help("\(item.name) · PID \(item.id.pid)")
            }.width(min: 115, ideal: 180)
            TableColumn("Remote address") { item in
                Text(item.flow.remote.description).monospacedDigit().lineLimit(1).truncationMode(.middle)
                    .help("Local \(item.flow.local.description) → Remote \(item.flow.remote.description)")
                    .textSelection(.enabled)
            }.width(min: 156, ideal: 245)
            TableColumn("Local port") { item in
                Text(String(item.flow.local.port)).monospacedDigit().foregroundStyle(.secondary)
                    .help(item.flow.local.description)
            }.width(70)
            TableColumn("Type") { item in
                Text(item.flow.transport.rawValue.uppercased()).foregroundStyle(.secondary)
            }.width(44)
            TableColumn("Down") { item in rate(item.rate.received, .teal) }.width(90)
            TableColumn("Up") { item in rate(item.rate.sent, .indigo) }.width(90)
            TableColumn("Control") { item in
                if monitor.rules.contains(where: { $0.matches(item.flow) }) {
                    Button("View rules") { showingRules = true }.buttonStyle(.link)
                } else {
                    Menu("Block") {
                        Button("This connection…") { pending = Rule(item.flow) }
                        Button("Endpoint for all apps…") { pending = Rule(item.flow, includeReconnects: true) }
                    }
                    .controlSize(.small)
                    .disabled(monitor.busy)
                }
            }.width(90)
        }
        .environment(\.defaultMinListRowHeight, 32)
        .overlay {
            if let failure = monitor.failure {
                ContentUnavailableView("Monitoring unavailable", systemImage: "exclamationmark.triangle", description: Text(failure))
            } else if rows.isEmpty {
                if search.isEmpty {
                    ContentUnavailableView("No active connections", systemImage: "network")
                } else {
                    ContentUnavailableView.search(text: search)
                }
            }
        }
    }

    private func rate(_ bytes: Int64, _ color: Color) -> some View {
        Text(speed(bytes)).monospacedDigit().foregroundStyle(bytes == 0 ? .secondary : color)
    }

    private var rulesTable: some View {
        Table(monitor.rules) {
            TableColumn("Remote address") { rule in Text(rule.remote.description).textSelection(.enabled) }
            TableColumn("Type") { rule in Text(rule.transport.rawValue.uppercased()) }.width(50)
            TableColumn("Local address") { rule in Text(rule.local?.description ?? "All apps and ports") }
            TableColumn("Control") { rule in
                Button("Remove") { monitor.setRules(monitor.rules.filter { $0 != rule }) }
                    .disabled(monitor.busy)
                    .controlSize(.small)
            }.width(90)
        }
        .environment(\.defaultMinListRowHeight, 32)
        .overlay {
            if monitor.rules.isEmpty {
                ContentUnavailableView("No block rules", systemImage: "shield", description: Text("Select Block next to a live connection to add a rule."))
            }
        }
    }
}
