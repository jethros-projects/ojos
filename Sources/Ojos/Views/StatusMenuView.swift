import SwiftUI

struct StatusMenuView: View {
    @Environment(\.openWindow) private var openWindow
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Text(statusLine)

        Divider()

        Button("Open Ojos") {
            NSApp.setActivationPolicy(.regular)
            DispatchQueue.main.async {
                openWindow(id: "main")
                NSApp.activate(ignoringOtherApps: true)
            }
        }

        Button("Apply Now") {
            model.applyAutomations(reason: "menu bar")
        }

        Button("Refresh Displays") {
            model.refreshDisplays()
        }

        Divider()

        Menu("Connected Displays") {
            if model.displays.isEmpty {
                Text("No displays detected")
            } else {
                ForEach(model.displays) { display in
                    Text(displayMenuTitle(display))
                }
            }
        }

        Divider()

        Button("Quit Ojos") {
            NSApp.terminate(nil)
        }
    }

    private var statusLine: String {
        let prefix = model.isWatching ? "Watching" : "Not Watching"
        guard !model.lastStatus.isEmpty else { return prefix }
        return "\(prefix): \(model.lastStatus)"
    }

    private func displayMenuTitle(_ display: DisplaySnapshot) -> String {
        let mode = display.currentMode.map(DisplayFormatting.modeTitle) ?? "No mode"
        return "\(display.displayName) - \(mode)"
    }
}
