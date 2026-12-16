import OjosCore
import SwiftUI

struct StatusMenu: View {
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        Button("Open Ojos") {
            activate { openWindow(id: "main") }
        }
        Button("Settings") {
            activate { openSettings() }
        }
        .keyboardShortcut(",")
        Button("Quit") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }

    private func activate(_ open: @escaping @MainActor () -> Void) {
        NSApp.setActivationPolicy(.regular)
        Task { @MainActor in
            open()
            NSApp.activate()
        }
    }
}
