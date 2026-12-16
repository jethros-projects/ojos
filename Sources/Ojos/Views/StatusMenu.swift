import OjosCore
import SwiftUI

struct StatusMenu: View {
    let model: SetupModel
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        if let error = model.fileError ?? model.displayError {
            Text(error)
        } else if let live = model.live, let setup = model.current {
            let state = model.state(of: setup)
            Text(model.busy ? "Checking displays…" : "\(model.name(of: setup)) · \(state.rawValue)")
            Divider()
            Section("Resolution") {
                ForEach(live.displays) { display in
                    Menu("\(display.name)    \(display.mode.resolution)") {
                        ForEach(display.choices, id: \.self) { choice in
                            let current = display.mode == choice
                            let saved = model.saved(live.id)?[display.id]?.offered == choice
                            let suffix = saved && !current ? " · Saved" : choice == display.defaultMode ? " · Default" : ""
                            Toggle(choice.title + suffix, isOn: Binding(
                                get: { current },
                                set: { _ in model.pick(choice, display: display.id, in: live.id) }
                            ))
                        }
                    }
                }
            }
            .disabled(model.busy)
            Divider()
            if state == .new {
                Button("Save This Setup", action: model.saveCurrent).disabled(model.busy)
            } else {
                Button("Restore Saved Resolutions", action: model.restore)
                    .disabled(state != .changed || model.busy)
                Button("Save Current Resolutions", action: model.saveCurrent)
                    .disabled((state != .changed && state != .problem) || model.busy)
            }
            Toggle("Restore Automatically", isOn: model.automatic(for: setup.id))
                .disabled(state == .new || model.busy)
            Button("Undo Last Change", action: model.undoLastChange)
                .disabled(!model.canUndo || model.busy)
        }
        Divider()
        Button("Open Ojos…") {
            activate { openWindow(id: "main") }
        }
        Button("Settings…") {
            activate { openSettings() }
        }
        .keyboardShortcut(",")
        Button("Quit Ojos") { NSApp.terminate(nil) }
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

extension SetupModel {
    func automatic(for id: Setup.ID) -> Binding<Bool> {
        Binding(get: { self.saved(id)?.automatic ?? false }, set: { self.setAutomatic($0, for: id) })
    }
}
