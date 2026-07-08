import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Form {
            Section("General") {
                LabeledContent("Open at login") {
                    Text(model.launchAtLogin ? "Enabled automatically" : "Not installed")
                        .foregroundStyle(model.launchAtLogin ? .green : .orange)
                }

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
}
