import SwiftUI

struct MenuPanel: View {
    let monitor: Monitor
    @AppStorage(Preference.menuOnly) private var menuOnly = true
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Circle().fill(monitor.failure == nil ? Color.green : .orange).frame(width: 7, height: 7)
                Text(monitor.failure == nil ? "\(monitor.connections.count) connections" : "Reconnecting…")
                    .font(.headline).monospacedDigit()
                Spacer()
                Text("Since launch").font(.caption).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 14)
            .frame(height: 32, alignment: .bottom)
            TrafficSummary(monitor: monitor)
            Divider()
            VStack(spacing: 1) {
                Button {
                    dismiss()
                    NSApp.activate(ignoringOtherApps: true)
                    openWindow(id: "activity")
                } label: {
                    row("Show Activity", icon: "waveform.path.ecg", shortcut: "⌘0")
                }
                .keyboardShortcut("0")
                Button {
                    dismiss()
                    NSApp.activate(ignoringOtherApps: true)
                    openSettings()
                } label: {
                    row("Settings…", icon: "gearshape", shortcut: "⌘,")
                }
                .keyboardShortcut(",")
                Divider().padding(.vertical, 4)
                Button { NSApp.terminate(nil) } label: {
                    row("Quit Wandering Forest", icon: "power", shortcut: menuOnly ? "⌥⌘Q" : "⌘Q")
                }
                .keyboardShortcut("q", modifiers: menuOnly ? [.option, .command] : .command)
                .disabled(monitor.busy)
            }
            .buttonStyle(PanelButtonStyle())
            .padding(6)
        }
        .lineLimit(1)
        .frame(width: 372, height: 310)
    }

    private func row(_ title: String, icon: String, shortcut: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon).frame(width: 16)
            Text(title)
            Spacer()
            Text(shortcut).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 9)
        .frame(height: 29)
        .contentShape(Rectangle())
    }
}

private struct PanelButtonStyle: ButtonStyle {
    @State private var hovered = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(.primary.opacity(configuration.isPressed ? 0.18 : hovered ? 0.09 : 0),
                        in: RoundedRectangle(cornerRadius: 6))
            .onHover { hovered = $0 }
    }
}
