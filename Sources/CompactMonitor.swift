import SwiftUI

struct CompactMonitor: View {
    let monitor: Monitor
    let search: String
    @Binding var pending: Rule?
    @Binding var showingRules: Bool
    let inspect: (Connection.ID) -> Void
    @State private var requestedGroup: CompactList.Row?
    @State private var expanded = Set<String>()
    @State private var list = CompactList()

    var body: some View {
        List {
            ForEach(list.groups) { group in
                HStack(spacing: 8) {
                    Button {
                        if !expanded.insert(group.id).inserted { expanded.remove(group.id) }
                    } label: {
                        HStack(spacing: 9) {
                            if let icon = group.icon {
                                Image(nsImage: icon).resizable().frame(width: 23, height: 23)
                            } else {
                                Image(systemName: "terminal.fill").foregroundStyle(.secondary).frame(width: 23)
                            }
                            Text(group.name).fontWeight(.medium).lineLimit(1).truncationMode(.middle)
                            Text(String(group.count)).font(.caption).foregroundStyle(.secondary)
                            Spacer(minLength: 4)
                            CompactRate(group: group)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityValue(expanded.contains(group.id) ? "Expanded" : "Collapsed")
                    .help(expanded.contains(group.id) ? "Hide connections" : "Show connections")
                    Toggle("Block", isOn: Binding(get: {
                        monitor.appFilter.enabled && monitor.appFilter.paths.contains(group.id)
                    }, set: { block in
                        if block { requestedGroup = group }
                        else { monitor.appFilter.set(group.id, blocked: false) }
                    }))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .tint(.red)
                    .disabled(monitor.appFilter.busy || !group.id.hasPrefix("/"))
                    .accessibilityLabel("Block new connections for \(group.name)")
                    .help(group.id.hasPrefix("/") ? "Block new connections for \(group.id), including reconnects." : "The executable path is unavailable.")
                }
                .padding(.vertical, 5)
                if expanded.contains(group.id) {
                    ForEach(group.items) { item in
                        HStack(spacing: 8) {
                            Button { inspect(item.id) } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.remoteAddress).lineLimit(1).truncationMode(.middle)
                                    Text("\(item.kind) · :\(String(item.flow.local.port))  \(item.rate.menuLabel)/s")
                                        .foregroundStyle(.secondary).font(.caption).monospacedDigit()
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .help("Inspect \(item.remoteAddress)")
                            ConnectionControl(monitor: monitor, flow: item.flow, pending: $pending, showingRules: $showingRules)
                        }
                        .padding(.leading, 32)
                        .padding(.vertical, 3)
                    }
                }
            }
        }
        .listStyle(.plain)
        .alert("Block new connections for \(requestedGroup?.name ?? "")?",
               isPresented: Binding(get: { requestedGroup != nil }, set: { if !$0 { requestedGroup = nil } }),
               presenting: requestedGroup) { group in
            Button("Block", role: .destructive) { monitor.appFilter.set(group.id, blocked: true) }
            Button("Cancel", role: .cancel) {}
        } message: { group in
            Text("This affects the whole group, including hidden rows and reconnects. Existing connections may continue. The rule stays after restart. macOS may ask you to approve the network filter.\n\n\(group.id)")
        }
        .overlay {
            if list.groups.isEmpty {
                if search.isEmpty {
                    ContentUnavailableView("No active connections", systemImage: "network")
                } else {
                    ContentUnavailableView.search(text: search)
                }
            }
        }
        .onAppear {
            monitor.compactList = list
            list.search = search
            list.update(monitor.connections)
        }
        .onChange(of: search) {
            list.search = search
            list.update(monitor.connections)
        }
        .onDisappear {
            if monitor.compactList === list { monitor.compactList = nil }
        }
    }
}
