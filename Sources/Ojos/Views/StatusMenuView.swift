import SwiftUI

struct StatusMenuView: View {
    @Environment(\.openWindow) private var openWindow
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Ojos")
                    .font(.headline)

                Spacer()

                Image(systemName: model.isWatching ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .foregroundStyle(model.isWatching ? .green : .orange)
            }

            Text(model.lastStatus)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)

            Divider()

            Button("Open") {
                openWindow(id: "main")
                NSApp.activate(ignoringOtherApps: true)
            }

            Button("Apply Now") {
                model.applyAutomations(reason: "menu bar")
            }

            Button("Refresh Displays") {
                model.refreshDisplays()
            }

            Divider()

            Text("Connected")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            ForEach(model.displays) { display in
                HStack {
                    Image(systemName: display.builtIn ? "laptopcomputer" : "display")
                        .foregroundStyle(.secondary)
                        .frame(width: 18)
                    Text(display.displayName)
                    Spacer()
                    Text(display.currentMode.map(DisplayFormatting.modeTitle) ?? "No mode")
                        .foregroundStyle(.secondary)
                }
                .lineLimit(1)
            }

            Divider()

            Button("Quit") {
                NSApp.terminate(nil)
            }
        }
        .padding(8)
        .frame(width: 280, alignment: .leading)
    }
}
