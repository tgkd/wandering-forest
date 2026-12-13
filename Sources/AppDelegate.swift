import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    static let startsInMenuBar = UserDefaults.standard.object(forKey: Preference.menuOnly) as? Bool ?? true
    private var shortcutMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        Self.applyMode(Self.startsInMenuBar)
        if Self.startsInMenuBar {
            DispatchQueue.main.async { Self.closeWindows() }
        }
        shortcutMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            Self.handleShortcut(event) ? nil : event
        }
    }

    static func handleShortcut(_ event: NSEvent) -> Bool {
        guard NSApp.activationPolicy() == .accessory,
              event.charactersIgnoringModifiers?.lowercased() == "q" else { return false }
        switch event.modifierFlags.intersection([.command, .shift, .option, .control]) {
        case .command:
            closeWindows()
        case [.command, .option]:
            NSApp.terminate(nil)
        default:
            return false
        }
        return true
    }

    static func applyMode(_ menuOnly: Bool) {
        let policy: NSApplication.ActivationPolicy = menuOnly ? .accessory : .regular
        guard NSApp.activationPolicy() != policy else { return }
        let window = NSApp.keyWindow
        if NSApp.setActivationPolicy(policy), let window {
            NSApp.activate()
            window.makeKeyAndOrderFront(nil)
        }
    }

    static func closeWindows() {
        guard NSApp.modalWindow == nil else { return }
        if let panel = NSApp.keyWindow as? NSPanel, !panel.styleMask.contains(.closable) {
            panel.orderOut(nil)
        }
        for window in NSApp.windows where window.isVisible && window.styleMask.contains(.closable) && window.attachedSheet == nil {
            window.performClose(nil)
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let shortcutMonitor { NSEvent.removeMonitor(shortcutMonitor) }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}
