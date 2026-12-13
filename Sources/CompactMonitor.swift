import SwiftUI

struct CompactMonitor: View {
    let monitor: Monitor
    let search: String
    @Binding var pending: Rule?
    @Binding var showingRules: Bool
    let inspect: (Connection.ID) -> Void
    @State private var expanded = Set<String>()
    @State private var list = CompactList()

    var body: some View {
        List(list.groups) { group in
            DisclosureGroup(isExpanded: Binding(get: { expanded.contains(group.id) }, set: { open in
                if open { expanded.insert(group.id) } else { expanded.remove(group.id) }
            })) {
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
                            .frame(width: 78)
                    }.padding(.vertical, 3)
                }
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
                .padding(.vertical, 5)
                .contentShape(Rectangle())
                .onTapGesture {
                    if !expanded.insert(group.id).inserted { expanded.remove(group.id) }
                }
            }
        }
        .listStyle(.plain)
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
