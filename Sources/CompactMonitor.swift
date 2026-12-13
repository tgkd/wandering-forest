import SwiftUI

struct CompactMonitor: View {
    let monitor: Monitor
    let rows: [Connection]
    @Binding var pending: Rule?
    @Binding var showingRules: Bool
    let inspect: (Connection.ID) -> Void
    @State private var expanded = Set<String>()

    var body: some View {
        List(AppGroup.group(rows)) { group in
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
                    if let app = group.items.first?.applicationPath {
                        Image(nsImage: NSWorkspace.shared.icon(forFile: app)).resizable().frame(width: 23, height: 23)
                    } else {
                        Image(systemName: "terminal.fill").foregroundStyle(.secondary).frame(width: 23)
                    }
                    Text(group.name).fontWeight(.medium).lineLimit(1).truncationMode(.middle)
                    Text(String(group.items.count)).font(.caption).foregroundStyle(.secondary)
                    Spacer(minLength: 4)
                    VStack(spacing: 2) {
                        meter(group.rate.sent, color: .purple)
                        meter(group.rate.received, color: .blue)
                    }.accessibilityHidden(true)
                    Text(group.rate.menuLabel).monospacedDigit().font(.caption)
                        .frame(width: 126, alignment: .trailing)
                }
                .help("Sent \(speed(group.rate.sent)) · Received \(speed(group.rate.received))")
                .padding(.vertical, 5)
                .contentShape(Rectangle())
                .onTapGesture {
                    if !expanded.insert(group.id).inserted { expanded.remove(group.id) }
                }
            }
        }
        .listStyle(.plain)
    }

    private func meter(_ bytes: Int64, color: Color) -> some View {
        let count = bytes == 0 ? 0 : min(8, 1 + Int(log10(Double(bytes))))
        return HStack(spacing: 1) {
            ForEach(0..<8, id: \.self) { i in
                RoundedRectangle(cornerRadius: 1).fill(i < count ? color : Color.secondary.opacity(0.16))
                    .frame(width: 3, height: 7)
            }
        }
    }
}
