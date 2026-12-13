import SwiftUI

@main
struct WanderingForestApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var monitor = Monitor()
    @AppStorage(Preference.rates) private var rates = true
    @AppStorage(Preference.colored) private var colored = true
    @AppStorage(Preference.simple) private var simple = true
    @Environment(\.openWindow) private var openWindow

    var body: some Scene {
        Window("Wandering Forest", id: "activity") {
            ActivityView(monitor: monitor)
        }
        .windowResizability(.contentSize)
        .defaultSize(width: simple ? 480 : 980, height: 640)
        Settings { SettingsView() }
        MenuBarExtra {
            if monitor.failure == nil {
                Text("\(monitor.connections.count) connections")
                Text("Up \(speed(monitor.current.sent))   Down \(speed(monitor.current.received))")
            } else {
                Text("Monitor unavailable")
            }
            Divider()
            Button("Show Activity") {
                openWindow(id: "activity")
                NSApp.activate(ignoringOtherApps: true)
            }
            .keyboardShortcut("0")
            SettingsLink { Text("Settings…") }
            Divider()
            Button("Quit Wandering Forest") { NSApp.terminate(nil) }
                .keyboardShortcut("q")
                .disabled(monitor.busy)
        } label: {
            if rates {
                Image(nsImage: MenuBarMeter.image(for: monitor.failure == nil ? monitor.current : nil, colored: colored))
                    .renderingMode(colored ? .original : .template)
                    .accessibilityLabel(monitor.failure == nil
                        ? "Upload \(speed(monitor.current.sent)), download \(speed(monitor.current.received))"
                        : "Monitor unavailable")
            } else {
                Image(systemName: "network").accessibilityLabel("Wandering Forest")
            }
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}
