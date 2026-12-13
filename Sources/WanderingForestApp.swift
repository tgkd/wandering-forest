import SwiftUI

@main
struct WanderingForestApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var monitor = Monitor()
    @Environment(\.openWindow) private var openWindow

    var body: some Scene {
        Window("Wandering Forest", id: "activity") {
            ActivityView(monitor: monitor)
        }
        .defaultSize(width: 930, height: 590)
        MenuBarExtra("Wandering Forest", systemImage: "network") {
            if monitor.failure == nil {
                Text("\(monitor.connections.count) connections")
                Text("Down \(speed(monitor.current.received))   Up \(speed(monitor.current.sent))")
            } else {
                Text("Monitor unavailable")
            }
            Divider()
            Button("Show Activity") {
                openWindow(id: "activity")
                NSApp.activate(ignoringOtherApps: true)
            }
            .keyboardShortcut("0")
            Button("Quit Wandering Forest") { NSApp.terminate(nil) }
                .keyboardShortcut("q")
                .disabled(monitor.busy)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}
