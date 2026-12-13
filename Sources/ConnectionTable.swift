import SwiftUI

struct ConnectionTable: View {
    let monitor: Monitor
    let rows: [Connection]
    @Binding var pending: Rule?
    @Binding var showingRules: Bool
    @Binding var selection: Connection.ID?
    @State private var order = [KeyPathComparator(\Connection.process)]

    var body: some View {
        VStack(spacing: 0) {
            Table(rows.sorted(using: order), selection: $selection, sortOrder: $order) {
                TableColumn("Process", value: \.process) { item in
                    HStack(spacing: 6) {
                        if let icon = NSRunningApplication(processIdentifier: item.id.pid)?.icon {
                            Image(nsImage: icon).resizable().frame(width: 18, height: 18)
                        } else {
                            Image(systemName: "terminal").foregroundStyle(.secondary).frame(width: 18)
                        }
                        Text(item.process).lineLimit(1).truncationMode(.middle)
                    }.help(item.path ?? item.name)
                }.width(min: 110, ideal: 165)
                TableColumn("PID", value: \.id.pid) { item in Text(String(item.id.pid)) }.width(52)
                TableColumn("Remote address", value: \.remoteAddress) { item in
                    Text(item.remoteAddress).lineLimit(1).truncationMode(.middle).help(item.remoteAddress)
                }.width(min: 140, ideal: 216)
                TableColumn("Local", value: \.id.flow.local.port) { item in
                    Text(String(item.flow.local.port)).help(item.flow.local.description)
                }.width(52)
                TableColumn("Type", value: \.kind).width(44)
                TableColumn("Down", value: \.rate.received) { item in rate(item.rate.received, .blue) }.width(88)
                TableColumn("Up", value: \.rate.sent) { item in rate(item.rate.sent, .purple) }.width(88)
                TableColumn("Control") { item in
                    ConnectionControl(monitor: monitor, flow: item.flow, pending: $pending, showingRules: $showingRules)
                }.width(80)
            }
            .environment(\.defaultMinListRowHeight, 30)
            Divider()
            if let item = rows.first(where: { $0.id == selection }) {
                ConnectionDetails(item: item, rules: monitor.rules, appBlocked: monitor.appFilter.enabled && monitor.appFilter.paths.contains(item.groupID))
            } else {
                Text("Select a connection to inspect it · \(rows.count) connections")
                    .foregroundStyle(.secondary).padding(12)
            }
        }
    }

    private func rate(_ bytes: Int64, _ color: Color) -> some View {
        Text(speed(bytes)).monospacedDigit().foregroundStyle(bytes == 0 ? .secondary : color)
    }
}
