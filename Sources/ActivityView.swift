import SwiftUI

struct ActivityView: View {
    let monitor: Monitor
    @AppStorage(Preference.simple) private var simple = true
    @State private var search = ""
    @State private var showingRules = false
    @State private var pending: Rule?
    @State private var selection: Connection.ID?

    var body: some View {
        let rows = monitor.connections.filter { $0.matches(search) }
        VStack(spacing: 0) {
            if !simple && !showingRules {
                RateChart(history: monitor.history)
                Divider()
            }
            HStack(spacing: 10) {
                if showingRules {
                    Button { showingRules = false } label: {
                        Label("Activity", systemImage: "chevron.left")
                    }
                    Spacer()
                    Text("Rules · \(monitor.rules.count)").font(.headline)
                } else {
                    HStack(spacing: 6) {
                        Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                        TextField("Search apps, addresses or ports", text: $search)
                            .textFieldStyle(.plain)
                        if !search.isEmpty {
                            Button { search = "" } label: { Image(systemName: "xmark.circle.fill") }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Clear search")
                        }
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
                    Button { showingRules = true } label: {
                        Label("Rules · \(monitor.rules.count)", systemImage: "shield")
                    }
                }
                if monitor.busy { ProgressView().controlSize(.small) }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            Divider()
            if showingRules {
                rulesList
            } else {
                Group {
                    if let failure = monitor.failure {
                        ContentUnavailableView("Retrying monitor", systemImage: "exclamationmark.triangle", description: Text(failure))
                    } else if rows.isEmpty {
                        if search.isEmpty {
                            ContentUnavailableView("No active connections", systemImage: "network")
                        } else {
                            ContentUnavailableView.search(text: search)
                        }
                    } else if simple {
                        CompactMonitor(monitor: monitor, rows: rows, pending: $pending, showingRules: $showingRules) { id in
                            selection = id
                            simple = false
                        }
                    } else {
                        ConnectionTable(monitor: monitor, rows: rows, pending: $pending,
                                        showingRules: $showingRules, selection: $selection)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                if simple {
                    Divider()
                    TrafficSummary(monitor: monitor)
                }
            }
        }
        .frame(minWidth: simple ? 410 : 900, maxWidth: simple ? 560 : .infinity, minHeight: 440)
        .toolbar {
            Button { simple.toggle() } label: {
                Label(simple ? "Show details" : "Simplify monitor", systemImage: simple ? "tablecells" : "list.bullet")
            }
            .help(simple ? "Show detailed monitor" : "Show simplified monitor")
            .disabled(showingRules)
            SettingsLink { Label("Settings", systemImage: "gearshape") }
                .help("Settings")
        }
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

    private var rulesList: some View {
        VStack(spacing: 0) {
            List(monitor.rules) { rule in
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("\(rule.transport.rawValue.uppercased()) · \(rule.remote.description)").fontWeight(.medium)
                        Text(rule.local?.description ?? "All apps and ports").foregroundStyle(.secondary)
                    }
                    .textSelection(.enabled)
                    Spacer()
                    Button("Remove") { monitor.setRules(monitor.rules.filter { $0 != rule }) }
                        .disabled(monitor.busy)
                }.padding(.vertical, 4)
            }
            .listStyle(.plain)
            .overlay {
                if monitor.rules.isEmpty {
                    ContentUnavailableView("No block rules", systemImage: "shield", description: Text("Select Block next to a connection to add a rule."))
                }
            }
            Divider()
            Text("Rules stay active until removed or until restart.").font(.caption).foregroundStyle(.secondary).padding(10)
        }
    }
}
