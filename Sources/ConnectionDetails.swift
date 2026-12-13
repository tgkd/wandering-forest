import SwiftUI

struct ConnectionDetails: View {
    let item: Connection
    let rules: [Rule]
    let appBlocked: Bool

    private var ruleStatus: String {
        if appBlocked { return "App · new connections" }
        let matches = rules.filter { $0.matches(item.flow) }
        if matches.contains(where: { $0.local == nil }) { return "Endpoint · all apps" }
        return matches.isEmpty ? "No matching rule" : "This connection"
    }

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 6) {
            GridRow {
                field("Local", item.flow.local.description)
                field("Remote", item.remoteAddress)
                field("Interface", item.interface.isEmpty ? "Unknown" : item.interface)
            }
            GridRow {
                field("Received", "\(item.totals.received.formatted()) B")
                field("Sent", "\(item.totals.sent.formatted()) B")
                field("Protocol", "\(item.kind) · \(item.flow.remote.ipv6 ? "IPv6" : "IPv4")")
            }
            GridRow {
                field("First seen", item.firstSeen.formatted(date: .abbreviated, time: .standard))
                field("Block rule", ruleStatus)
                field("State", item.flow.transport == .tcp ? "Established" : "Connected")
            }
            field("Executable", item.path ?? item.name).gridCellColumns(3)
        }
        .font(.callout)
        .padding(14)
        .textSelection(.enabled)
    }

    private func field(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(label).foregroundStyle(.secondary)
            Text(value).lineLimit(2).truncationMode(.middle).help(value)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
