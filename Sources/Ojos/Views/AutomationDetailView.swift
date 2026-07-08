import SwiftUI

struct AutomationDetailView: View {
    @EnvironmentObject private var model: AppModel
    @Binding var automation: DisplayAutomation

    private var triggerDisplay: DisplaySnapshot? {
        model.displays.first(where: automation.trigger.matches)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                header

                RuleSection(
                    title: "When",
                    subtitle: "Choose the monitor that starts this automation."
                ) {
                    VStack(spacing: 12) {
                        FieldRow(title: "Monitor") {
                            TriggerDisplayPicker(automation: $automation)
                                .environmentObject(model)
                        }

                        Divider()

                        FieldRow(title: "Connection") {
                            ConnectionBadge(isConnected: triggerDisplay != nil)
                        }

                        FieldRow(title: "Hardware match") {
                            Text(DisplayFormatting.matcherIdentity(automation.trigger))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                    }
                }

                RuleSection(
                    title: "Then",
                    subtitle: "Set one or more displays to saved resolutions."
                ) {
                    VStack(spacing: 0) {
                        if automation.assignments.isEmpty {
                            ContentUnavailableView(
                                "No display settings",
                                systemImage: "display.trianglebadge.exclamationmark",
                                description: Text("Add a display setting to complete this automation.")
                            )
                            .padding(.vertical, 12)
                        }

                        ForEach($automation.assignments) { $assignment in
                            AssignmentEditor(
                                automation: automation,
                                assignment: $assignment,
                                onDelete: { deleteAssignment(id: assignment.id) }
                            )
                            .environmentObject(model)

                            if assignment.id != automation.assignments.last?.id {
                                Divider()
                            }
                        }

                        Button {
                            addAssignment()
                        } label: {
                            Label("Add Display Setting", systemImage: "plus")
                        }
                        .buttonStyle(.bordered)
                        .padding(.top, automation.assignments.isEmpty ? 0 : 14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }

                RuleSection(
                    title: "Connected Displays",
                    subtitle: "Current displays and resolutions on this Mac."
                ) {
                    VStack(spacing: 0) {
                        ForEach(model.displays) { display in
                            ConnectedDisplayRow(display: display)

                            if display.id != model.displays.last?.id {
                                Divider()
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 24)
            .frame(maxWidth: 940, alignment: .leading)
        }
        .navigationTitle(automation.name)
        .safeAreaInset(edge: .bottom) {
            StatusBar()
                .environmentObject(model)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(automation.name)
                        .font(.title2.weight(.semibold))
                        .lineLimit(1)
                        .frame(minWidth: 280)
                }

                Spacer()

                Toggle("Enabled", isOn: $automation.isEnabled)
                    .toggleStyle(.switch)
            }

            HStack(spacing: 10) {
                ConnectionBadge(isConnected: triggerDisplay != nil)

                Text(triggerDisplay?.displayName ?? "Waiting for the selected monitor")
                    .foregroundStyle(.secondary)
            }
            .font(.callout)
        }
    }

    private func addAssignment() {
        let target: AssignmentTarget = automation.assignments.contains(where: { $0.target == .builtInDisplay })
            ? .triggerDisplay
            : .builtInDisplay

        let targetDisplay = model.displayForAssignment(
            ResolutionAssignment(id: UUID(), target: target, mode: fallbackMode()),
            automation: automation
        )

        automation.assignments.append(
            ResolutionAssignment(
                id: UUID(),
                target: target,
                mode: targetDisplay?.currentMode?.matcher ?? fallbackMode()
            )
        )
    }

    private func deleteAssignment(id: UUID) {
        automation.assignments.removeAll { $0.id == id }
    }

    private func fallbackMode() -> DisplayModeMatcher {
        DisplayModeMatcher(
            width: 1496,
            height: 967,
            pixelWidth: 2992,
            pixelHeight: 1934,
            refreshRate: 120,
            requireHiDPI: true
        )
    }
}

private struct RuleSection<Content: View>: View {
    var title: String
    var subtitle: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.headline)
                Text(subtitle)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 0) {
                content
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
        }
    }
}

private struct FieldRow<Content: View>: View {
    var title: String
    @ViewBuilder var content: Content

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 8) {
            GridRow(alignment: .firstTextBaseline) {
                Text(title)
                    .foregroundStyle(.secondary)
                    .frame(width: 132, alignment: .leading)
                content
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .font(.callout)
    }
}

private struct TriggerDisplayPicker: View {
    @EnvironmentObject private var model: AppModel
    @Binding var automation: DisplayAutomation

    var body: some View {
        Picker("Trigger monitor", selection: selectedDisplayID) {
            Text("Choose a monitor").tag(Optional<UInt32>.none)
            ForEach(model.displays.filter { !$0.builtIn }) { display in
                Text(display.displayName)
                    .tag(Optional(display.id))
            }
        }
        .labelsHidden()
        .frame(maxWidth: 360, alignment: .leading)
    }

    private var selectedDisplayID: Binding<UInt32?> {
        Binding(
            get: {
                model.displays.first(where: automation.trigger.matches)?.id
            },
            set: { newValue in
                guard let newValue,
                      let display = model.displays.first(where: { $0.id == newValue }) else { return }
                automation.trigger = display.matcher
                automation.name = "\(display.displayName) setup"
            }
        )
    }
}

private struct AssignmentEditor: View {
    @EnvironmentObject private var model: AppModel
    var automation: DisplayAutomation
    @Binding var assignment: ResolutionAssignment
    var onDelete: () -> Void

    private var targetDisplay: DisplaySnapshot? {
        model.displayForAssignment(assignment, automation: automation)
    }

    private var modeChoices: [DisplayMode] {
        targetDisplay?.modes ?? []
    }

    private var hasSavedModeChoice: Bool {
        modeChoices.contains(where: assignment.mode.matches)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                Label(assignment.target.title, systemImage: assignment.target.iconName)
                    .font(.headline)

                Spacer()

                if let targetDisplay {
                    Text(targetDisplay.displayName)
                        .foregroundStyle(.secondary)
                } else {
                    Text("Not available")
                        .foregroundStyle(.orange)
                }

                Button(role: .destructive) {
                    onDelete()
                } label: {
                    Image(systemName: "trash")
                }
                .buttonStyle(.borderless)
                .help("Remove this display setting")
            }

            FieldRow(title: "Display to change") {
                Picker("Display to change", selection: $assignment.target) {
                    ForEach(AssignmentTarget.allCases) { target in
                        Text(target.editorTitle).tag(target)
                    }
                }
                .labelsHidden()
                .frame(maxWidth: 300, alignment: .leading)
            }

            FieldRow(title: "Resolution") {
                VStack(alignment: .leading, spacing: 5) {
                    Picker("Resolution", selection: $assignment.mode) {
                        if !hasSavedModeChoice {
                            Text("Saved: \(DisplayFormatting.matcherModeTitle(assignment.mode))")
                                .tag(assignment.mode)
                        }

                        ForEach(modeChoices) { mode in
                            Text(DisplayFormatting.modePickerTitle(mode))
                                .tag(mode.matcher)
                        }
                    }
                    .labelsHidden()
                    .disabled(modeChoices.isEmpty)
                    .frame(maxWidth: 360, alignment: .leading)

                    Text(DisplayFormatting.matcherModeDetail(assignment.mode))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
        .padding(.vertical, 14)
    }
}

private struct ConnectedDisplayRow: View {
    var display: DisplaySnapshot

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: display.builtIn ? "laptopcomputer" : "display")
                .font(.title3)
                .foregroundStyle(display.main ? Color.accentColor : Color.secondary)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(display.displayName)
                        .font(.headline)
                    if display.main {
                        Text("Main")
                            .font(.caption.weight(.medium))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(.quaternary, in: Capsule())
                    }
                }

                Text(DisplayFormatting.displayIdentity(display))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 3) {
                Text(display.currentMode.map(DisplayFormatting.modeTitle) ?? "No resolution")
                    .font(.headline)
                Text(display.currentMode.map(DisplayFormatting.modeSubtitle) ?? "")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 12)
    }
}

private struct ConnectionBadge: View {
    var isConnected: Bool

    var body: some View {
        Label(isConnected ? "Connected" : "Waiting", systemImage: isConnected ? "checkmark.circle.fill" : "clock")
            .foregroundStyle(isConnected ? .green : .secondary)
            .labelStyle(.titleAndIcon)
    }
}

private struct StatusBar: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        HStack(spacing: 12) {
            Label(model.isWatching ? "Watching" : "Watcher paused",
                  systemImage: model.isWatching ? "checkmark.circle" : "exclamationmark.triangle")
                .foregroundStyle(model.isWatching ? .green : .orange)

            Text(model.lastStatus)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.tail)

            Spacer()

            Button("Apply Now") {
                model.applyAutomations(reason: "detail")
            }
            .buttonStyle(.borderedProminent)
        }
        .font(.callout)
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .background(.bar)
    }
}

private extension AssignmentTarget {
    var iconName: String {
        switch self {
        case .triggerDisplay:
            return "display"
        case .builtInDisplay:
            return "laptopcomputer"
        case .mainDisplay:
            return "macwindow"
        }
    }

    var editorTitle: String {
        switch self {
        case .triggerDisplay:
            return "Connected monitor"
        case .builtInDisplay:
            return "MacBook display"
        case .mainDisplay:
            return "Main display"
        }
    }
}
