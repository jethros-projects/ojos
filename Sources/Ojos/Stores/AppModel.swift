import Foundation
import SwiftUI

@MainActor
final class AppModel: ObservableObject {
    @Published var displays: [DisplaySnapshot] = []
    @Published var automations: [DisplayAutomation] = [] {
        didSet {
            guard didLoad else { return }
            saveAutomations()
        }
    }
    @Published var selectedAutomationID: UUID?
    @Published var lastStatus = "Starting"
    @Published var isWatching = false
    @Published var launchAtLogin = false

    private let displayService = DisplayService()
    private let repository = AutomationRepository()
    private let loginItemService = LoginItemService()
    private var monitor: DisplayChangeMonitor?
    private var didLoad = false
    private var pendingApply: DispatchWorkItem?

    init() {
        refreshDisplays()
        automations = repository.load(seedingWith: displays)
        selectedAutomationID = automations.first?.id
        launchAtLogin = loginItemService.isInstalled()
        didLoad = true
        saveAutomations()
        ensureLaunchAtLogin()
        startWatching()
        applyAutomations(reason: "startup")
    }

    func refreshDisplays() {
        displays = displayService.activeDisplays()
    }

    func startWatching() {
        guard monitor == nil else { return }

        let monitor = DisplayChangeMonitor { [weak self] reason in
            Task { @MainActor in
                self?.scheduleApply(reason: reason)
            }
        }

        do {
            try monitor.start()
            self.monitor = monitor
            isWatching = true
        } catch {
            isWatching = false
            lastStatus = error.localizedDescription
        }
    }

    func scheduleApply(reason: String) {
        pendingApply?.cancel()

        let workItem = DispatchWorkItem { [weak self] in
            self?.applyAutomations(reason: reason)
        }

        pendingApply = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2, execute: workItem)
    }

    func applyAutomations(reason: String) {
        refreshDisplays()
        var report = ApplyReport()

        for automation in automations where automation.isEnabled {
            guard let triggerDisplay = displays.first(where: automation.trigger.matches) else {
                report.skipped.append("\(automation.name): trigger not connected")
                continue
            }

            for assignment in automation.assignments {
                guard let targetDisplay = targetDisplay(for: assignment.target, triggerDisplay: triggerDisplay) else {
                    report.failures.append("\(automation.name): \(assignment.target.title) is not available")
                    continue
                }

                do {
                    try displayService.apply(assignment.mode, to: targetDisplay)
                    report.applied.append(targetDisplay.displayName)
                } catch {
                    report.failures.append("\(targetDisplay.displayName): \(error.localizedDescription)")
                }
            }
        }

        refreshDisplays()
        lastStatus = report.summary
    }

    func addAutomation() {
        refreshDisplays()
        let external = displays.first(where: { !$0.builtIn })
        let builtIn = displays.first(where: { $0.builtIn })
        let now = Date()
        let trigger = external?.matcher ?? DisplayMatcher(builtIn: false, main: nil, vendor: nil, model: nil, serial: nil, displayName: "External display")
        let externalMode = external?.currentMode?.matcher
        let builtInMode = builtIn?.currentMode?.matcher
        var assignments: [ResolutionAssignment] = []

        if let externalMode {
            assignments.append(ResolutionAssignment(id: UUID(), target: .triggerDisplay, mode: externalMode))
        }

        if let builtInMode {
            assignments.append(ResolutionAssignment(id: UUID(), target: .builtInDisplay, mode: builtInMode))
        }

        let automation = DisplayAutomation(
            id: UUID(),
            name: "\(trigger.displayName ?? "Display") setup",
            isEnabled: true,
            trigger: trigger,
            assignments: assignments,
            createdAt: now,
            updatedAt: now
        )

        automations.append(automation)
        selectedAutomationID = automation.id
    }

    func deleteSelectedAutomation() {
        guard let selectedAutomationID else { return }
        automations.removeAll { $0.id == selectedAutomationID }
        self.selectedAutomationID = automations.first?.id
    }

    func automation(id: UUID) -> DisplayAutomation? {
        automations.first { $0.id == id }
    }

    func updateAutomation(_ automation: DisplayAutomation) {
        guard let index = automations.firstIndex(where: { $0.id == automation.id }) else { return }
        var updated = automation
        updated.updatedAt = Date()
        automations[index] = updated
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try loginItemService.install()
            } else {
                try loginItemService.uninstall()
            }

            launchAtLogin = enabled
            lastStatus = enabled ? "Launch at login enabled" : "Launch at login disabled"
        } catch {
            launchAtLogin = loginItemService.isInstalled()
            lastStatus = error.localizedDescription
        }
    }

    func ensureLaunchAtLogin() {
        do {
            try loginItemService.install()
            launchAtLogin = loginItemService.isInstalled()
        } catch {
            launchAtLogin = loginItemService.isInstalled()

            if !launchAtLogin {
                lastStatus = "Could not add login item: \(error.localizedDescription)"
            }
        }
    }

    func targetDisplay(for target: AssignmentTarget, triggerDisplay: DisplaySnapshot) -> DisplaySnapshot? {
        switch target {
        case .triggerDisplay:
            return triggerDisplay
        case .builtInDisplay:
            return displays.first(where: { $0.builtIn })
        case .mainDisplay:
            return displays.first(where: { $0.main })
        }
    }

    func displayForAssignment(_ assignment: ResolutionAssignment, automation: DisplayAutomation) -> DisplaySnapshot? {
        guard let triggerDisplay = displays.first(where: automation.trigger.matches) else {
            return nil
        }

        return targetDisplay(for: assignment.target, triggerDisplay: triggerDisplay)
    }

    private func saveAutomations() {
        do {
            try repository.save(automations)
        } catch {
            lastStatus = "Could not save automations: \(error.localizedDescription)"
        }
    }
}
