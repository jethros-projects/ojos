import OjosCore
import SwiftUI

struct SettingsView: View {
    let model: SetupModel
    let login: LoginItem

    var body: some View {
        Form {
            Section {
                Toggle(isOn: Binding(get: { login.status == .enabled }, set: { login.configure(enabled: $0) })) {
                    Text("Launch at login")
                    Text("Also listed in System Settings, under General › Login Items.")
                }
                .toggleStyle(.switch)
                .disabled(login.status == .approval || login.status == .unavailable)
                if login.status == .approval || login.status == .unavailable || login.errorMessage != nil {
                    Text(login.errorMessage ?? (login.status == .approval
                        ? "Allow Ojos to launch in System Settings." : "Launch at login is unavailable. Open the Ojos app bundle."))
                        .foregroundStyle(.orange)
                    Button("Open Login Items…", action: login.openSettings)
                }
                LabeledContent("Display watcher") {
                    Text(model.displayError == nil ? "Running" : "Waiting for displays")
                        .foregroundStyle(model.displayError == nil ? Color.green : .secondary)
                }
            }
            Section("Saved setups file") {
                LabeledContent {
                    Button("Show in Finder") {
                        if FileManager.default.fileExists(atPath: model.file.path) {
                            NSWorkspace.shared.activateFileViewerSelecting([model.file])
                        } else {
                            NSWorkspace.shared.open(model.file.deletingLastPathComponent())
                        }
                    }
                    .disabled(!model.hasFile && !FileManager.default.fileExists(atPath: model.file.deletingLastPathComponent().path))
                } label: {
                    Text("~/.config/ojos/setups.json").font(.system(.callout, design: .monospaced))
                }
                if let error = model.fileError { Text(error).foregroundStyle(.orange) }
                else if !model.hasFile {
                    Text("Save a setup to create this file.").foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle("General")
        .fixedSize(horizontal: false, vertical: true)
        .onAppear { login.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            login.refresh()
        }
    }
}
