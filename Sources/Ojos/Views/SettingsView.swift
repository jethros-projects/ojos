import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Form {
            Section("General") {
                Toggle("Open Ojos at login", isOn: launchAtLogin)
                    .toggleStyle(.switch)

                LabeledContent("Watcher") {
                    Text(model.isWatching ? "Running" : "Unavailable")
                        .foregroundStyle(model.isWatching ? .green : .orange)
                }
            }

            Section("Files") {
                LabeledContent("Automations") {
                    Text(AppPaths.automationsURL.path)
                        .textSelection(.enabled)
                        .foregroundStyle(.secondary)
                }

                LabeledContent("Login item") {
                    Text(AppPaths.loginAgentURL.path)
                        .textSelection(.enabled)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .padding()
    }

    private var launchAtLogin: Binding<Bool> {
        Binding(
            get: { model.launchAtLogin },
            set: { model.setLaunchAtLogin($0) }
        )
    }
}
