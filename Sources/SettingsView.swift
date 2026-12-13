import SwiftUI

enum Preference {
    static let rates = "showMenuBarRates"
    static let colored = "coloredMenuBarRates"
    static let simple = "simplifiedMonitor"
}

struct SettingsView: View {
    @AppStorage(Preference.rates) private var rates = true
    @AppStorage(Preference.colored) private var colored = true
    @AppStorage(Preference.simple) private var simple = true

    var body: some View {
        Form {
            Section("Menu bar") {
                Toggle("Show upload and download rates", isOn: $rates)
                Text("Upload on top, download below (bytes per second).")
                    .font(.callout).foregroundStyle(.secondary)
                Picker("Rate style", selection: $colored) {
                    Text("Colored").tag(true)
                    Text("Monochrome").tag(false)
                }
                .pickerStyle(.segmented)
                .disabled(!rates)
            }
            Section("Monitor") {
                Toggle("Use simplified monitor", isOn: $simple)
                Text("Group connections by app. Turn this off to inspect individual connections.")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 400, height: 310)
    }
}
