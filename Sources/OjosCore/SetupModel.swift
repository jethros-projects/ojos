import Foundation
import Observation

@MainActor
package protocol DisplayController {
    func read() throws -> [Display]
    func apply(_ changes: [Display], to setup: Setup.ID) throws
    func watch(_ changed: @escaping @MainActor (Bool) -> Void)
}

@MainActor @Observable
package final class SetupModel {
    private struct Undo {
        let library: Library
        let changes: [Display]
    }

    private let controller: any DisplayController
    private let store: SetupStore
    private var library = Library()
    private var undo: Undo?
    private var pending: Task<Void, Never>?
    private var woke = false
    private var lastDisplayIDs: Setup.ID?
    package private(set) var live: Setup?
    package private(set) var fileError: String?
    package private(set) var displayError: String?
    package struct Notice: Equatable {
        package enum Action { case save, undo, dismiss }
        package let text: String
        package let action: Action
        let id = UUID()

        init(_ text: String, action: Action = .undo) {
            self.text = text
            self.action = action
        }
    }
    package private(set) var notice: Notice?
    package var selection: Setup.ID?
    package var pendingDeletion: Setup?
    package var renaming: Setup.ID?
    package var nameDraft = ""

    package var file: URL { store.url }
    package private(set) var hasFile = false
    package var busy: Bool { pending != nil }
    package var canUndo: Bool { undo != nil }
    package var others: [Setup] { library.setups.filter { $0.id != live?.id } }
    package var selected: Setup? { selection.flatMap { library[$0] } ?? live }
    package var current: Setup? { live.map { library[$0.id] ?? $0 } }
    package func saved(_ id: Setup.ID) -> Setup? { library[id] }
    package func name(of setup: Setup) -> String { library[nameFor: setup.id] ?? setup.name }

    package init(controller: any DisplayController, config: URL) {
        self.controller = controller
        store = SetupStore(config: config)
        do {
            library = try store.load()
            hasFile = FileManager.default.fileExists(atPath: store.url.path)
        } catch {
            fileError = error.localizedDescription
        }
        controller.watch { [weak self] wake in self?.schedule(wake: wake) }
        refresh()
    }

    package func state(of setup: Setup) -> SetupState {
        guard library[setup.id] != nil else { return .new }
        if setup.unavailable != nil { return .problem }
        guard let live, setup.id == live.id else { return .away }
        return setup.differences(from: live).isEmpty ? .match : .changed
    }

    private func schedule(wake: Bool) {
        woke = woke || wake
        pending?.cancel()
        pending = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(1)) } catch { return }
            guard let self else { return }
            pending = nil
            let restore = woke
            woke = false
            refresh(wake: restore)
        }
    }

    private func snapshot() throws -> Setup {
        let displays = try controller.read()
        guard !displays.isEmpty else { throw OjosError("Waiting for displays…") }
        let setup = Setup(displays: displays)
        guard setup.id.count == displays.count else {
            throw OjosError("Two displays have the same hardware identity. Ojos can’t safely tell them apart.")
        }
        return setup
    }

    func refresh(wake: Bool = false) {
        let next: Setup
        do {
            next = try snapshot()
            displayError = nil
        } catch {
            displayError = error.localizedDescription
            live = nil
            undo = nil
            return
        }
        let connected = next.id != lastDisplayIDs
        lastDisplayIDs = next.id
        if connected || wake || live?.differences(from: next).isEmpty == false {
            undo = nil
            notice = nil
        }
        if connected {
            renaming = nil
            selection = next.id
        }
        live = next
        guard fileError == nil else { return }
        var updated = library
        updated[next.id] = library[next.id]?.refreshed(with: next) ?? library.imported(for: next)
        do {
            if updated != library { try persist(updated) }
        } catch { return }
        guard connected || wake else { return }
        if let saved = library[next.id] {
            if saved.automatic { restore() }
        } else if connected {
            notice = Notice("This is a new setup. Save it and Ojos restores it every time.", action: .save)
        }
    }

    private func persist(_ updated: Library) throws {
        do {
            try store.save(updated)
            hasFile = true
            library = updated
        } catch {
            fileError = "Couldn’t save setups. \(error.localizedDescription)"
            throw error
        }
    }

    private func perform(allowDuringRefresh: Bool = false, _ operation: () throws -> Void) {
        guard (!busy || allowDuringRefresh), fileError == nil else { return }
        do {
            do { try store.checkUnchanged() } catch {
                fileError = error.localizedDescription
                return
            }
            try operation()
        } catch {
            notice = Notice(error.localizedDescription, action: .dismiss)
        }
    }

    private func verify(_ expected: Setup) throws {
        let actual = try snapshot()
        guard actual.id == expected.id, expected.differences(from: actual).isEmpty else {
            schedule(wake: false)
            throw OjosError("The displays changed. Try again once they’ve settled.")
        }
    }

    private func change(_ changes: [Display], on live: Setup) throws {
        guard !changes.isEmpty else { return }
        try controller.apply(changes, to: live.id)
        let after = try snapshot()
        guard after.id == live.id, changes.allSatisfy({ target in
            after[target.id].map { target.mode.matches($0.mode) } == true
        }) else {
            schedule(wake: false)
            throw OjosError("macOS didn’t confirm the requested resolution.")
        }
        self.live = after
    }

    package func pick(_ mode: Mode, display: Display.ID, in id: Setup.ID) {
        perform {
            guard var setup = library[id] ?? (live?.id == id ? live : nil),
                  let index = setup.displays.firstIndex(where: { $0.id == display }),
                  setup.displays[index].choices.contains(mode) else { return }
            let before = library
            setup.displays[index].mode = mode
            let target = setup.displays[index]
            var revert: [Display] = []
            if let live, live.id == id, let actual = live[display] {
                try verify(live)
                if !mode.matches(actual.mode) {
                    try change([target], on: live)
                    revert = [actual]
                }
            }
            guard setup != library[id] || !revert.isEmpty else { return }
            var updated = library
            updated[id] = setup
            do {
                try persist(updated)
            } catch {
                if let live, !revert.isEmpty { try change(revert, on: live) }
                throw error
            }
            undo = Undo(library: before, changes: revert)
            notice = Notice(live?.id == id ? "\(target.shortName) set to \(mode.resolution) and saved"
                : "Saved for the next time \(name(of: setup)) connects")
        }
    }

    package func saveCurrent() {
        perform {
            guard var setup = live else { return }
            try verify(setup)
            setup.automatic = library[setup.id]?.automatic ?? true
            try edit(setup.id, value: setup)
            notice = Notice(setup.automatic ? "Saved. Ojos restores this whenever these displays connect." : "Saved.")
        }
    }

    package func restore() {
        perform {
            guard let live, let saved = library[live.id] else { return }
            let changes = saved.differences(from: live).filter { $0.offered != nil }
            guard !changes.isEmpty else { return }
            try verify(live)
            try change(changes, on: live)
            undo = Undo(library: library, changes: changes.compactMap { live[$0.id] })
            notice = Notice(saved.unavailable == nil ? "Restored your \(name(of: saved)) setup" : "Some saved resolutions aren’t available.")
        }
    }

    private func edit(_ id: Setup.ID, value: Setup?) throws {
        var updated = library
        updated[id] = value
        if value == nil {
            updated[nameFor: id] = nil
            if !updated.legacy.isEmpty { updated.excluded.insert(id) }
        }
        try record(updated)
    }

    private func record(_ updated: Library) throws {
        let before = library
        try persist(updated)
        undo = Undo(library: before, changes: [])
    }

    package func beginRename(_ setup: Setup) {
        guard !busy, fileError == nil else { return }
        selection = setup.id
        nameDraft = name(of: setup)
        renaming = setup.id
    }

    package func finishRename() {
        guard let id = renaming else { return }
        renaming = nil
        perform(allowDuringRefresh: true) {
            guard let setup = library[id] ?? (live?.id == id ? live : nil) else { return }
            let label = nameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
            let custom = label.isEmpty || label == setup.name ? nil : label
            guard library[nameFor: id] != custom else { return }
            var updated = library
            updated[nameFor: id] = custom
            try record(updated)
            notice = Notice("Renamed to “\(name(of: setup))”")
        }
    }

    package func setAutomatic(_ enabled: Bool, for id: Setup.ID) {
        perform {
            guard var setup = library[id] else { return }
            setup.automatic = enabled
            try edit(id, value: setup)
            notice = nil
        }
    }

    package func delete(_ id: Setup.ID) {
        perform {
            guard let setup = library[id] else { return }
            let oldName = name(of: setup)
            try edit(id, value: nil)
            if selection == id { selection = live?.id }
            notice = Notice("Deleted “\(oldName)”")
        }
    }

    package func undoLastChange() {
        perform {
            guard let undo else { return }
            if let live, !undo.changes.isEmpty {
                try verify(live)
                try change(undo.changes, on: live)
            }
            if library != undo.library { try persist(undo.library) }
            self.undo = nil
            notice = nil
        }
    }

    package func dismissNotice() { notice = nil }
}
