import SwiftUI

/// Settings, Account and Devices first as on Android; then the theme.
struct SettingsView: View {
    @Environment(Model.self) private var model

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            List {
                Section("Account") {
                    pair("name", model.accountName)
                    pair("username", model.username.isEmpty ? "none" : model.username)
                    pair("Jami ID", model.me, copy: true)
                    pair("state", model.registration.lowercased())
                }
                .listRowBackground(Theme.panel)
                Section("Devices") {
                    ForEach(model.devices.sorted { $0.key == model.deviceID || ($1.key != model.deviceID && $0.value < $1.value) }, id: \.key) { d in
                        HStack {
                            Text(d.value.isEmpty ? String(d.key.prefix(8)) : d.value).foregroundStyle(Theme.bright)
                            Spacer()
                            Text(d.key == model.deviceID ? "this device" : String(d.key.prefix(8)))
                                .font(.caption).foregroundStyle(Theme.quiet)
                        }
                    }
                }
                .listRowBackground(Theme.panel)
                Section("Appearance") {
                    Picker("Theme", selection: $model.themeChoice) {
                        Text("Same as my Omarchy desktop").tag("desktop")
                        ForEach(Palette.all, id: \.name) { p in Text(p.name).tag(p.name) }
                    }
                    .pickerStyle(.navigationLink)
                    if model.themeChoice == "desktop" {
                        Text(model.desktopTheme.isEmpty
                             ? "Your desktop Copper has not sent its theme yet (it does when it starts, when the theme changes, and every half hour)."
                             : "Your desktop: \(model.desktopTheme)")
                            .font(.caption).foregroundStyle(Theme.quiet)
                    }
                }
                .listRowBackground(Theme.panel)
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .copperBar("Settings")
        }
    }

    private func pair(_ key: String, _ value: String, copy: Bool = false) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(key).foregroundStyle(Theme.quiet)
            Spacer(minLength: 12)
            Text(value).foregroundStyle(Theme.bright).lineLimit(1).truncationMode(.middle)
                .textSelection(.enabled)
        }
        .contextMenu {
            if copy { Button("Copy") { UIPasteboard.general.string = value } }
        }
    }
}
