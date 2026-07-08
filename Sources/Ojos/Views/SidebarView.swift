import SwiftUI

struct SidebarView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        List(selection: $model.selectedAutomationID) {
            Section("Automations") {
                ForEach(model.automations) { automation in
                    AutomationSidebarRow(automation: automation, isConnected: isConnected(automation))
                        .tag(automation.id)
                        .contextMenu {
                            Button("Apply Now") {
                                model.applyAutomations(reason: "sidebar")
                            }
                        }
                }
            }

            Section("Connected Displays") {
                ForEach(model.displays) { display in
                    DisplaySidebarRow(display: display)
                }
            }
        }
        .listStyle(.sidebar)
        .navigationTitle("Automations")
        .navigationSplitViewColumnWidth(min: 220, ideal: 240, max: 300)
        .safeAreaInset(edge: .bottom) {
            VStack(alignment: .leading, spacing: 6) {
                Label(model.isWatching ? "Watching" : "Watcher unavailable",
                      systemImage: model.isWatching ? "checkmark.circle" : "exclamationmark.triangle")
                    .foregroundStyle(model.isWatching ? .green : .orange)
                Text(model.lastStatus)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            .font(.caption)
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.bar)
        }
    }

    private func isConnected(_ automation: DisplayAutomation) -> Bool {
        model.displays.contains(where: automation.trigger.matches)
    }
}

private struct AutomationSidebarRow: View {
    var automation: DisplayAutomation
    var isConnected: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: iconName)
                .foregroundStyle(iconColor)
                .frame(width: 18)

            VStack(alignment: .leading, spacing: 2) {
                Text(automation.name)
                    .lineLimit(1)
                Text(statusText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }

    private var iconName: String {
        if !automation.isEnabled { return "pause.circle" }
        return isConnected ? "checkmark.circle.fill" : "clock"
    }

    private var iconColor: Color {
        if !automation.isEnabled { return .secondary }
        return isConnected ? .green : .secondary
    }

    private var statusText: String {
        if !automation.isEnabled { return "Disabled" }
        return isConnected ? "Ready" : "Waiting for monitor"
    }
}

private struct DisplaySidebarRow: View {
    var display: DisplaySnapshot

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: display.builtIn ? "laptopcomputer" : "display")
                .foregroundStyle(display.main ? Color.accentColor : Color.secondary)
                .frame(width: 18)

            VStack(alignment: .leading, spacing: 2) {
                Text(display.displayName)
                    .lineLimit(1)
                Text(display.currentMode.map(DisplayFormatting.modeTitle) ?? "No mode")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }
}
