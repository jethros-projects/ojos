import Foundation
import Testing
@testable import OjosCore

private func mode(_ width: Int, _ height: Int, hz: Double = 60, scale: Int = 2) -> Mode {
    Mode(width: width, height: height, pixelWidth: width * scale, pixelHeight: height * scale, refreshRate: hz)
}

private let normal = mode(2560, 1440)
private let large = mode(2880, 1620)
private let panel = mode(1512, 982)
private let wide = mode(1800, 1169)
private let lg = Display(name: "UltraFine 5K", builtIn: false, main: false, vendor: 7789, model: 23709, serial: 7,
                         mode: normal, choices: [large, normal])
private let laptop = Display(name: "Built-in", builtIn: true, main: true, vendor: 1, model: 1, serial: 0,
                             mode: panel, choices: [wide, panel])
private let dell = Display(name: "Dell", builtIn: false, main: false, vendor: 2, model: 3, serial: 4,
                           mode: normal, choices: [large, normal])
private let desk: Setup.ID = [lg.id, laptop.id]

@MainActor
private final class Screens: DisplayController {
    var displays = [lg, laptop]
    var changes: [[Display]] = []
    var refuse = false
    var ignore = false
    var onApply: (() throws -> Void)?
    var afterApply: (() -> Void)?
    var event: (@MainActor (Bool) -> Void)?

    func read() -> [Display] { displays }
    func watch(_ changed: @escaping @MainActor (Bool) -> Void) { event = changed }
    func apply(_ targets: [Display], to setup: Setup.ID) throws {
        #expect(Set(displays.map(\.id)) == setup)
        if refuse { throw OjosError("Rejected") }
        if ignore { return }
        changes.append(targets)
        try onApply?()
        for target in targets {
            let i = try #require(displays.firstIndex { $0.id == target.id })
            #expect(displays[i].choices.contains(target.mode))
            displays[i].mode = target.mode
            if let origin = target.origin { displays[i].origin = origin }
        }
        afterApply?()
    }
}

final class Sandbox {
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    deinit { try? FileManager.default.removeItem(at: root) }

    @discardableResult
    func write(_ data: Data, at path: String) throws -> URL {
        let url = root.appending(path: path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url)
        return url
    }
}

@MainActor
struct SetupTests {
    private let sandbox = Sandbox()
    private let screens = Screens()
    private func start() -> SetupModel { SetupModel(controller: screens, config: sandbox.root) }

    private func positioned(_ display: Display, _ x: Int32, _ y: Int32) -> Display {
        var screen = display
        screen.origin = DisplayOrigin(x: x, y: y)
        return screen
    }

    @Test func movePreservesTheMainDisplayAndVerticalOffsetAndUndoes() throws {
        let right = positioned(lg, 1512, -280)
        let primary = positioned(laptop, 0, 0)
        screens.displays = [right, primary]
        let model = start()
        let live = try #require(model.live)
        #expect(live.order?.ids == [laptop.id, lg.id])
        model.move(laptop.id, to: 1, in: live)
        #expect(screens.changes.count == 1)
        #expect(screens.displays == [positioned(lg, -2560, -280), primary])
        #expect(model.saved(desk)?.order?.ids == [lg.id, laptop.id])
        #expect(model.live?.order == model.saved(desk)?.order)
        model.undoLastChange()
        #expect(screens.displays == [right, primary])
        #expect(model.saved(desk) == nil)
    }

    @Test func restoreAndResizeUseTheNewWidthInOneTransaction() throws {
        let primary = positioned(laptop, 0, 0)
        screens.displays = [positioned(lg, -2560, -100), primary]
        let model = start()
        model.saveCurrent()
        model.pick(large, display: lg.id, in: desk)
        #expect(screens.displays[0].origin == DisplayOrigin(x: -2880, y: -100))
        #expect(model.saved(desk)?.order?.ids == [lg.id, laptop.id])
        screens.displays = [positioned(lg, 1512, -250), primary]
        let restarted = start()
        #expect(screens.changes.count == 2)
        #expect(screens.displays[0].mode == large)
        #expect(screens.displays[0].origin == DisplayOrigin(x: -2880, y: -100))
        restarted.undoLastChange()
        #expect(screens.displays == [positioned(lg, 1512, -250), primary])
        let current = try #require(restarted.current)
        #expect(restarted.state(of: current) == .changed)
        restarted.saveCurrent()
        #expect(restarted.saved(desk)?.order?.ids == [laptop.id, lg.id])
    }

    @Test func dragSnapsToEdgesAndCenterThenSavesAndUndoesTheLivePosition() throws {
        let primary = positioned(laptop, 0, 0)
        let right = positioned(lg, 1512, -200)
        screens.displays = [right, primary]
        let model = start()
        model.saveCurrent()
        let live = try #require(model.live)
        let axis = try #require(live.alignment(for: lg.id))
        #expect(axis.dragged(by: 19, scale: 0.1) == 0)
        #expect(axis.dragged(by: -6, scale: 0.1) == -229)
        #expect(axis.dragged(by: -28, scale: 0.1) == -458)
        let target = axis.dragged(by: -15, scale: 0.1)
        #expect(target == -350)
        model.align(lg.id, at: target, in: live)
        #expect(screens.displays == [positioned(lg, 1512, -350), primary])
        #expect(model.saved(desk)?.displays == screens.displays)
        #expect(model.notice?.text == "Display position changed and saved")
        #expect(model.notice?.action == .undo)
        model.undoLastChange()
        #expect(screens.displays == live.displays)
        #expect(model.saved(desk) == live)
        #expect(screens.changes.count == 2)
    }

    @Test func alignmentInAStackStopsAtBothNeighboursAndKeepsTheMainFixed() throws {
        let primary = positioned(laptop, 0, 0)
        screens.displays = [positioned(lg, 0, 982), primary, positioned(dell, 1000, 2422)]
        let model = start()
        let live = try #require(model.live)
        let axis = try #require(live.alignment(for: lg.id))
        #expect(axis.dragged(by: -500, scale: 0.1) == -1559)
        #expect(axis.dragged(by: 500, scale: 0.1) == 1511)
        model.align(lg.id, at: -1560, in: live)
        model.align(laptop.id, at: 100, in: live)
        #expect(screens.changes.isEmpty)
        model.align(lg.id, at: -1559, in: live)
        #expect(screens.displays == [positioned(lg, -1559, 982), primary, positioned(dell, 1000, 2422)])
        #expect(model.saved(live.id)?.order == live.order)
        model.align(lg.id, at: 300, in: live)
        #expect(screens.changes.count == 1)
        screens.displays = live.displays
        model.refresh(wake: true)
        #expect(screens.displays[0].origin == DisplayOrigin(x: -1559, y: 982))
    }

    @Test func alignmentRejectsMixedUnpositionedAndStaleDisplays() throws {
        let primary = positioned(laptop, 0, 0)
        let right = positioned(lg, 1512, 0)
        let mixed = Setup(displays: [primary, right, positioned(dell, 0, -1440)])
        #expect(mixed.alignment(for: lg.id) == nil)
        #expect(Setup(displays: [primary, lg]).alignment(for: lg.id) == nil)
        screens.displays = [right, primary]
        let model = start()
        let live = try #require(model.live)
        screens.displays[0].origin = DisplayOrigin(x: 1512, y: 20)
        model.align(lg.id, at: -100, in: live)
        #expect(screens.changes.isEmpty)
        #expect(model.saved(desk) == nil)
    }

    @Test func orderDriftRestoresOnReconnectButNotWhileEditingInSystemSettings() throws {
        let primary = positioned(laptop, 0, 0)
        screens.displays = [positioned(lg, 1512, 20), primary]
        let model = start()
        model.saveCurrent()
        screens.displays[0].origin = DisplayOrigin(x: -2560, y: 60)
        model.refresh()
        #expect(model.state(of: try #require(model.current)) == .changed)
        #expect(!model.canUndo)
        #expect(screens.changes.isEmpty)
        screens.displays = [primary]
        model.refresh()
        screens.displays = [positioned(lg, -2560, 60), primary]
        model.refresh()
        #expect(screens.changes.count == 1)
        #expect(screens.displays == [positioned(lg, 1512, 20), primary])
        #expect(model.notice?.action == .undo)
    }

    @Test func heightDriftCanBeRestoredUndoneOrSaved() throws {
        let primary = positioned(laptop, 0, 0)
        let saved = positioned(lg, 1512, -151)
        let edited = positioned(lg, 1512, -79)
        screens.displays = [saved, primary]
        let model = start()
        model.saveCurrent()
        screens.displays[0] = edited
        model.refresh()
        let setup = try #require(model.current)
        #expect(model.state(of: setup) == .changed)
        #expect(setup.arrangementDifference(from: try #require(model.live)) == "The vertical alignment has changed.")
        #expect(screens.changes.isEmpty)
        model.restore()
        #expect(screens.displays == [saved, primary])
        #expect(model.state(of: setup) == .match)
        model.undoLastChange()
        #expect(screens.displays == [edited, primary])
        model.saveCurrent()
        #expect(model.saved(desk)?[lg.id]?.origin == edited.origin)
        screens.displays[0] = saved
        model.refresh(wake: true)
        #expect(screens.displays == [edited, primary])
        screens.displays[0] = saved
        model.refresh()
        model.move(lg.id, to: 0, in: try #require(model.live))
        #expect(screens.displays[0] == positioned(lg, -2560, -151))
        #expect(model.saved(desk)?[lg.id]?.origin == screens.displays[0].origin)
    }

    @Test func stackRestoresHorizontalAlignmentAndToleratesOnePointOfRounding() throws {
        let primary = positioned(laptop, 0, 0)
        screens.displays = [positioned(lg, -100, -1440), primary]
        let model = start()
        model.saveCurrent()
        screens.displays[0] = positioned(lg, -70, -1440)
        model.refresh()
        let setup = try #require(model.current)
        #expect(setup.arrangementDifference(from: try #require(model.live)) == "The horizontal alignment has changed.")
        screens.afterApply = { [weak screens] in screens?.displays[0].origin = DisplayOrigin(x: -99, y: -1440) }
        model.restore()
        screens.afterApply = nil
        #expect(screens.changes.first?.first?.origin == DisplayOrigin(x: -100, y: -1440))
        #expect(model.notice?.action == .undo)
        for x: Int32 in [-100, -99, -101] {
            screens.displays[0] = positioned(lg, x, -1440)
            model.refresh(wake: true)
            #expect(model.state(of: setup) == .match)
        }
        #expect(screens.changes.count == 1)
        screens.displays[0] = positioned(lg, -98, -1440)
        model.refresh()
        #expect(model.state(of: setup) == .changed)
    }

    @Test func shrinkingAHighDisplayKeepsItsSavedOrderWithoutForcingALiveOrigin() throws {
        let primary = positioned(laptop, 0, 0)
        var high = positioned(lg, 1512, -1500)
        high.mode = large
        screens.displays = [high, primary]
        let model = start()
        model.saveCurrent()
        let order = try #require(model.current?.order)
        model.pick(normal, display: lg.id, in: desk)
        #expect(screens.changes.count == 1)
        #expect(screens.changes.first?.first?.origin == nil)
        #expect(screens.displays[0].mode == normal)
        #expect(model.saved(desk)?[lg.id]?.mode == normal)
        #expect(model.saved(desk)?.order == order)
        model.undoLastChange()
        #expect(screens.displays == [high, primary])
        screens.displays = [primary]
        model.refresh()
        model.pick(normal, display: lg.id, in: desk)
        #expect(model.saved(desk)?.order == order)
        #expect(screens.changes.count == 2)
        screens.displays = [high, primary]
        model.refresh()
        #expect(screens.displays[0].mode == normal)
        #expect(screens.changes.count == 3)
        #expect(screens.changes.last?.first?.origin == DisplayOrigin(x: 1512, y: -1439))
        #expect(model.saved(desk)?.order == order)
    }

    @Test func unavailableSizeRestoresSideAtLiveHeightWithoutRepeatedWakeChanges() throws {
        let primary = positioned(laptop, 0, 0)
        var high = positioned(lg, 1512, -1500)
        high.mode = large
        screens.displays = [high, primary]
        let model = start()
        model.saveCurrent()
        screens.displays = [primary]
        model.refresh()
        let smaller = Display(name: lg.name, builtIn: false, main: false, vendor: lg.vendor,
                              model: lg.model, serial: lg.serial, mode: normal, choices: [normal])
        screens.displays = [positioned(smaller, -2560, -100), primary]
        model.refresh()
        #expect(screens.displays == [positioned(smaller, 1512, -100), primary])
        #expect(model.state(of: try #require(model.current)) == .problem)
        model.refresh(wake: true)
        model.refresh(wake: true)
        #expect(screens.changes.count == 1)
        #expect(model.notice == nil)
        #expect(model.saved(desk)?[lg.id]?.origin == high.origin)
        screens.displays[0] = positioned(lg, 1512, -100)
        model.refresh(wake: true)
        #expect(screens.displays == [high, primary])
    }

    @Test func modeOnlyPickRemembersTheConnectedHeightReportedByMacOS() throws {
        let primary = positioned(laptop, 0, 0)
        var high = positioned(lg, 1512, -1500)
        high.mode = large
        screens.displays = [high, primary]
        let model = start()
        model.saveCurrent()
        let adjusted = positioned(lg, 1512, -1320)
        screens.afterApply = { [weak screens] in screens?.displays[0].origin = adjusted.origin }
        model.pick(normal, display: lg.id, in: desk)
        screens.afterApply = nil
        #expect(screens.changes.first?.first?.origin == nil)
        #expect(model.saved(desk)?[lg.id] == adjusted)
        #expect(model.state(of: try #require(model.current)) == .match)
        model.refresh(wake: true)
        #expect(screens.changes.count == 1)
        #expect(screens.displays == [adjusted, primary])
    }

    @Test func movingAStackWithDifferentSavedWidthsPreservesLiveAlignment() throws {
        let primary = positioned(laptop, 0, 0)
        screens.displays = [positioned(lg, -100, -1440), primary]
        let model = start()
        model.saveCurrent()
        screens.displays[0].mode = large
        screens.displays[0].origin = DisplayOrigin(x: -2700, y: -1620)
        model.refresh()
        model.move(lg.id, to: 1, in: try #require(model.live))
        #expect(screens.displays[0].origin == DisplayOrigin(x: -2700, y: 982))
        #expect(screens.displays[0].mode == large)
        #expect(model.saved(desk)?[lg.id]?.mode == normal)
        #expect(model.saved(desk)?.order?.ids == [laptop.id, lg.id])
    }

    @Test func oldSetupAndLegacyImportNeverInventAnOrder() throws {
        let model = start()
        model.saveCurrent()
        let original = try Data(contentsOf: model.file)
        #expect(!String(decoding: original, as: UTF8.self).contains("\"origin\""))
        screens.displays = [positioned(lg, -2560, -50), positioned(laptop, 0, 0)]
        let next = start()
        #expect(try Data(contentsOf: model.file) == original)
        #expect(next.saved(desk)?.order == nil)
        next.pick(wide, display: laptop.id, in: desk)
        #expect(next.saved(desk)?.order == nil)
        #expect(screens.changes.count == 1)
        #expect(screens.changes[0].allSatisfy { $0.origin == nil })
        let other = Sandbox()
        try other.write(fixture(), at: "ojos/automations.json")
        let imported = SetupModel(controller: screens, config: other.root)
        #expect(imported.saved(desk)?.order == nil)
        #expect(screens.changes.flatMap { $0 }.allSatisfy { $0.origin == nil })
    }

    @Test func verticalAndThreeDisplayMovesKeepThePrimaryAnchored() throws {
        let primary = positioned(laptop, 0, 0)
        screens.displays = [positioned(lg, -200, -1440), primary, positioned(dell, 160, 982)]
        let model = start()
        let live = try #require(model.live)
        #expect(live.order?.vertical == true)
        model.move(lg.id, to: 2, in: live)
        #expect(screens.displays == [positioned(lg, -200, 2422), primary, positioned(dell, 160, 982)])
        model.undoLastChange()
        #expect(screens.displays == live.displays)
        screens.displays = [positioned(lg, -2560, 100), primary, positioned(dell, 1512, -50)]
        model.refresh()
        model.move(dell.id, to: 0, in: try #require(model.live))
        #expect(screens.displays == [positioned(lg, -2560, 100), primary, positioned(dell, -5120, -50)])
    }

    @Test func staleMovesAndUnconfirmedMovesNeverSave() throws {
        screens.displays = [positioned(lg, 1512, 0), positioned(laptop, 0, 0)]
        let model = start()
        let live = try #require(model.live)
        screens.ignore = true
        model.move(lg.id, to: 0, in: live)
        #expect(model.saved(desk) == nil)
        #expect(model.notice?.action == .dismiss)
        let next = start()
        screens.ignore = false
        screens.displays[0].origin = DisplayOrigin(x: 1512, y: 50)
        next.move(lg.id, to: 0, in: live)
        #expect(screens.changes.isEmpty)
        #expect(next.notice?.action == .dismiss)
        #expect(next.saved(desk) == nil)
    }

    @Test func moveRollsBackOnWriteFailureAndRejectsNonlinearMaps() throws {
        let primary = positioned(laptop, 0, 0)
        screens.displays = [positioned(lg, 1512, -90), primary]
        let model = start()
        model.saveCurrent()
        let before = try #require(model.live)
        screens.onApply = { try Data("changed".utf8).write(to: model.file) }
        model.move(lg.id, to: 0, in: before)
        screens.onApply = nil
        #expect(model.fileError != nil)
        #expect(screens.displays == before.displays)
        #expect(screens.changes.count == 2)
        #expect(Setup(displays: [primary, positioned(lg, 1512, 0), positioned(dell, 0, -1440)]).order == nil)
        #expect(Setup(displays: [primary, lg]).order == nil)
    }

    @Test func pickSavesTheWholeSetupAndUndoRestoresBoth() throws {
        let model = start()
        let current = try #require(model.current)
        #expect(model.state(of: current) == .new)
        #expect(model.notice?.action == .save)
        model.pick(large, display: lg.id, in: desk)
        #expect(screens.displays.map(\.mode) == [large, panel])
        #expect(model.current?.displays.map(\.mode) == [large, panel])
        #expect(model.notice?.action == .undo)
        #expect(try SetupStore(config: sandbox.root).load()[desk]?.automatic == true)
        model.undoLastChange()
        #expect(screens.displays == [lg, laptop])
        #expect(model.saved(desk) == nil)
        #expect(!model.canUndo)
        #expect(try SetupStore(config: sandbox.root).load().setups.isEmpty)
    }

    @Test func driftRestoreUndoAndSaveCurrent() throws {
        let model = start()
        model.saveCurrent()
        screens.displays[0].mode = large
        screens.displays[1].mode = wide
        model.refresh()
        let saved = try #require(model.current)
        #expect(model.state(of: saved) == .changed)
        #expect(screens.changes.isEmpty)
        model.restore()
        #expect(screens.changes.count == 1)
        #expect(screens.displays == [lg, laptop])
        #expect(model.state(of: saved) == .match)
        model.refresh()
        model.undoLastChange()
        #expect(screens.displays.map(\.mode) == [large, wide])
        model.setAutomatic(false, for: desk)
        model.saveCurrent()
        #expect(model.saved(desk)?.automatic == false)
        #expect(model.saved(desk)?.displays.map(\.mode) == [large, wide])
        #expect(screens.changes.count == 2)
        model.undoLastChange()
        #expect(model.saved(desk)?.displays == [lg, laptop])
        #expect(screens.changes.count == 2)
    }

    @Test func transientReadFailureIsNotAReconnect() throws {
        screens.displays = [laptop]
        let model = start()
        model.saveCurrent()
        screens.displays = [lg, laptop]
        model.refresh()
        model.saveCurrent()
        screens.displays[0].mode = large
        model.refresh()
        let away = try #require(model.others.first)
        model.beginRename(away)
        model.nameDraft = "Travel"
        let connected = screens.displays
        screens.displays = []
        model.refresh()
        #expect(model.displayError != nil)
        screens.displays = connected
        model.refresh()
        #expect(model.displayError == nil)
        #expect(screens.changes.isEmpty)
        #expect(screens.displays[0].mode == large)
        #expect(model.selection == away.id)
        #expect(model.renaming == away.id)
        model.finishRename()
        #expect(model.name(of: away) == "Travel")
        model.refresh(wake: true)
        #expect(screens.displays[0].mode == normal)
    }

    @Test func aDifferentSetupAfterAReadFailureStillRestores() {
        let model = start()
        model.saveCurrent()
        screens.displays = [laptop]
        model.refresh()
        screens.displays = []
        model.refresh()
        screens.displays = [lg, laptop]
        screens.displays[0].mode = large
        model.refresh()
        #expect(model.selection == desk)
        #expect(screens.displays[0].mode == normal)
        #expect(screens.changes.count == 1)
    }

    @Test func editAwayThenReconnectWithoutDependingOnEnumerationOrder() throws {
        let model = start()
        model.saveCurrent()
        screens.displays = [laptop]
        model.refresh()
        #expect(!model.canUndo)
        #expect(model.others.map(\.id) == [desk])
        model.pick(large, display: lg.id, in: desk)
        #expect(screens.changes.isEmpty)
        screens.displays = [laptop, lg]
        model.refresh()
        #expect(model.selection == desk)
        #expect(screens.displays.map(\.mode) == [panel, large])
        model.setAutomatic(false, for: desk)
        screens.displays = [lg, laptop]
        let restarted = start()
        restarted.refresh(wake: true)
        #expect(screens.changes.count == 1)
        restarted.setAutomatic(true, for: desk)
        restarted.refresh(wake: true)
        #expect(screens.changes.count == 2)
    }

    @Test func deleteConnectedAndAwayWithUndo() {
        let model = start()
        model.saveCurrent()
        model.delete(desk)
        #expect(model.current?.id == desk)
        #expect(model.saved(desk) == nil)
        model.undoLastChange()
        screens.displays = [laptop]
        model.refresh()
        model.selection = desk
        model.delete(desk)
        #expect(model.selection == [laptop.id])
        #expect(model.others.isEmpty)
        model.undoLastChange()
        #expect(model.others.map(\.id) == [desk])
        #expect(screens.changes.isEmpty)
    }

    @Test func renameSurvivesSavingPickingReconnectionAndRestart() throws {
        let model = start()
        model.saveCurrent()
        let original = try #require(model.current)
        model.beginRename(original)
        #expect(model.nameDraft == original.name)
        model.nameDraft = "  Editing desk 🌿  "
        model.finishRename()
        #expect(model.name(of: original) == "Editing desk 🌿")
        #expect(screens.changes.isEmpty)
        model.undoLastChange()
        #expect(model.name(of: original) == original.name)
        model.beginRename(original)
        model.nameDraft = "Studio"
        model.finishRename()
        model.pick(large, display: lg.id, in: desk)
        model.saveCurrent()
        screens.displays = [laptop]
        model.refresh()
        let away = try #require(model.others.first)
        #expect(model.name(of: away) == "Studio")
        model.beginRename(away)
        model.nameDraft = "Desk"
        model.finishRename()
        screens.displays = [laptop, lg]
        let restarted = start()
        let connected = try #require(restarted.current)
        #expect(restarted.name(of: connected) == "Desk")
        #expect(screens.displays.map(\.mode) == [panel, large])
        restarted.beginRename(connected)
        restarted.nameDraft = "  "
        restarted.finishRename()
        #expect(restarted.name(of: connected) == connected.name)
        restarted.undoLastChange()
        #expect(restarted.name(of: connected) == "Desk")
        restarted.delete(desk)
        #expect(restarted.name(of: connected) == connected.name)
        restarted.undoLastChange()
        #expect(restarted.name(of: connected) == "Desk")
    }

    @Test func screenNotificationDuringEditingDoesNotLoseTheName() throws {
        let model = start()
        model.saveCurrent()
        let setup = try #require(model.current)
        model.beginRename(setup)
        model.nameDraft = "Home"
        screens.event?(false)
        model.finishRename()
        #expect(start().name(of: setup) == "Home")
        #expect(screens.changes.isEmpty)
    }

    @Test func namingANewSetupDoesNotSaveOrActivateResolutions() throws {
        let model = start()
        let setup = try #require(model.current)
        model.beginRename(setup)
        model.nameDraft = "Home"
        model.finishRename()
        let next = start()
        #expect(next.name(of: setup) == "Home")
        #expect(next.state(of: setup) == .new)
        #expect(next.saved(desk) == nil)
        #expect(screens.changes.isEmpty)
        next.saveCurrent()
        #expect(next.name(of: setup) == "Home")
        next.beginRename(setup)
        next.nameDraft = "Discard"
        next.renaming = nil
        next.finishRename()
        #expect(next.name(of: setup) == "Home")
    }

    @Test func renameIsAnOptionalAdditionToTheOriginalSetupFile() throws {
        let data = try fixture()
        let old = try sandbox.write(data, at: "ojos/automations.json")
        let model = start()
        let setup = try #require(model.current)
        let initial = try Data(contentsOf: model.file)
        model.beginRename(setup)
        model.nameDraft = "Office"
        model.finishRename()
        let after = try Data(contentsOf: model.file)
        var json = try #require(JSONSerialization.jsonObject(with: after) as? [String: Any])
        #expect(json.removeValue(forKey: "names") != nil)
        let before = try #require(JSONSerialization.jsonObject(with: initial) as? NSDictionary)
        #expect(before.isEqual(to: json))
        #expect(try Data(contentsOf: old) == data)
        model.undoLastChange()
        #expect(try Data(contentsOf: model.file) == initial)
    }

    @Test func rejectUnavailableAndFailedChanges() throws {
        let model = start()
        model.pick(wide, display: lg.id, in: desk)
        #expect(screens.changes.isEmpty)
        screens.refuse = true
        model.pick(large, display: lg.id, in: desk)
        #expect(model.notice?.text == "Rejected")
        #expect(model.saved(desk) == nil)
        screens.refuse = false
        screens.ignore = true
        model.pick(large, display: lg.id, in: desk)
        #expect(model.notice?.action == .dismiss)
        #expect(model.saved(desk) == nil)
    }

    @Test func staleOrAmbiguousScreensNeverChange() {
        let model = start()
        screens.displays = [laptop]
        model.pick(large, display: lg.id, in: desk)
        #expect(model.saved(desk) == nil)
        screens.displays = [lg, lg]
        let ambiguous = start()
        #expect(ambiguous.displayError != nil)
        #expect(ambiguous.live == nil)
        #expect(screens.changes.isEmpty)
    }

    @Test func coalescesScreenNotificationsAndKeepsWake() async throws {
        let model = start()
        model.saveCurrent()
        screens.displays[0].mode = large
        screens.event?(true)
        screens.event?(false)
        #expect(model.busy)
        try await Task.sleep(for: .milliseconds(1300))
        #expect(!model.busy)
        #expect(screens.changes.count == 1)
        #expect(screens.displays == [lg, laptop])
    }

    @Test(arguments: ["ojos", "display-automations"])
    func legacyImportUsesTargetsInOrderAndNeverResurrectsDeletedSetup(directory: String) throws {
        let data = try fixture()
        let original = try sandbox.write(data, at: "\(directory)/automations.json")
        screens.displays = [laptop]
        let model = start()
        #expect(model.saved([laptop.id]) == nil)
        model.saveCurrent()
        screens.displays = [lg, laptop]
        let next = start()
        #expect(screens.displays.map(\.mode) == [large, wide])
        #expect(next.saved(desk)?.displays.map(\.mode) == [large, wide])
        #expect(screens.changes.count == 1)
        next.delete(desk)
        screens.displays = [lg, laptop]
        let afterDelete = start()
        #expect(afterDelete.saved(desk) == nil)
        #expect(screens.changes.count == 1)
        screens.displays = [lg, dell, laptop]
        afterDelete.refresh()
        #expect(screens.displays.map(\.mode) == [large, normal, wide])
        #expect(try Data(contentsOf: original) == data)
    }

    @Test func exactIdentityAndUnavailableModeArePreserved() throws {
        try sandbox.write(fixture(), at: "ojos/automations.json")
        screens.displays = [Display(name: "Same", builtIn: false, main: false, vendor: lg.vendor,
                                     model: lg.model, serial: 8, mode: normal, choices: [normal]), laptop]
        let model = start()
        #expect(screens.changes.isEmpty)
        screens.displays = [Display(name: "Changed", builtIn: false, main: false, vendor: lg.vendor,
                                     model: lg.model, serial: 7, mode: normal, choices: [normal]), laptop]
        model.refresh()
        let setup = try #require(model.saved(desk))
        #expect(model.state(of: setup) == .problem)
        #expect(setup.unavailable?.mode == large)
        #expect(screens.displays.map(\.mode) == [normal, wide])
        model.saveCurrent()
        #expect(model.current?.unavailable == nil)
    }

    @Test func migrationKeepsAnEarlierAvailableAssignment() throws {
        try sandbox.write(fixture(), at: "ojos/automations.json")
        let main = Display(name: lg.name, builtIn: false, main: true, vendor: lg.vendor, model: lg.model,
                           serial: lg.serial, mode: normal, choices: [large, normal])
        screens.displays = [main]
        let model = start()
        let setup = try #require(model.current)
        #expect(screens.displays[0].mode == large)
        #expect(setup.displays[0].mode == large)
        #expect(model.state(of: setup) == .match)
    }

    @Test func primaryFileWinsAndBuiltInIsIndependentOfMain() throws {
        try sandbox.write(fixture(), at: "display-automations/automations.json")
        try sandbox.write(Data("[]".utf8), at: "ojos/automations.json")
        #expect(start().saved(desk) == nil)
        try sandbox.write(fixture(), at: "ojos/automations.json")
        let main = Display(name: "Main", builtIn: false, main: true, vendor: 2, model: 2, serial: 2,
                           mode: normal, choices: [normal, wide])
        let builtIn = Display(name: "Panel", builtIn: true, main: false, vendor: 1, model: 1, serial: 0,
                              mode: wide, choices: [panel, wide])
        screens.displays = [lg, builtIn, main]
        let model = start()
        #expect(model.saved([lg.id, builtIn.id, main.id])?.displays.map(\.mode) == [large, panel, wide])
        #expect(screens.displays.map(\.mode) == [large, panel, wide])
        #expect(screens.changes.count == 1)
    }

    @Test func failureDuringSaveRollsBackTheModeWithoutOverwriting() throws {
        let model = start()
        model.saveCurrent()
        let changed = Data("replaced".utf8)
        screens.onApply = { try changed.write(to: model.file) }
        model.pick(large, display: lg.id, in: desk)
        screens.onApply = nil
        #expect(model.fileError != nil)
        #expect(try Data(contentsOf: model.file) == changed)
        #expect(screens.displays == [lg, laptop])
        #expect(screens.changes.count == 2)
    }

    @Test(arguments: ["ojos/automations.json", "display-automations/automations.json", "ojos/setups.json"])
    func unreadableInputIsNotReplacedOrBypassed(path: String) throws {
        if path != "display-automations/automations.json" {
            try sandbox.write(fixture(), at: "display-automations/automations.json")
        }
        let bad = Data("not JSON".utf8)
        let file = try sandbox.write(bad, at: path)
        let model = start()
        #expect(model.fileError != nil)
        model.saveCurrent()
        model.pick(large, display: lg.id, in: desk)
        #expect(screens.changes.isEmpty)
        #expect(try Data(contentsOf: file) == bad)
        if path != "ojos/setups.json" { #expect(!FileManager.default.fileExists(atPath: model.file.path)) }
    }

    @Test func futureVersionAndConcurrentEditsAreProtected() throws {
        let model = start()
        model.saveCurrent()
        let future = try JSONEncoder().encode(Library(version: 12))
        try future.write(to: model.file)
        model.pick(large, display: lg.id, in: desk)
        #expect(screens.changes.isEmpty)
        #expect(start().fileError != nil)
        #expect(try Data(contentsOf: model.file) == future)
    }

    @Test func modeMatchingRespectsScaleAndRefreshTolerance() {
        #expect(normal.matches(mode(2560, 1440, hz: 59.96)))
        #expect(!normal.matches(mode(2560, 1440, hz: 59.9)))
        #expect(!normal.matches(mode(2560, 1440, scale: 1)))
    }

    @Test func retinaPickerOffersOnlyTheFiveFullHeightSizes() {
        let sizes = [(2056, 1329), (1728, 1117), (1496, 967), (1312, 848), (1168, 755)]
        let expected = sizes.map { mode($0.0, $0.1, hz: 120) }
        let alternates = sizes.map { mode($0.0, $0.1) } + [mode(1728, 1080), mode(3456, 2234, scale: 1)]
        let display = Display(name: "Retina", builtIn: true, main: true, vendor: 1, model: 1, serial: 0,
                              mode: expected[1], choices: alternates + expected, defaultMode: expected[1])
        #expect(display.pickerModes(current: expected[1]) == expected)
        #expect(display.choices == alternates + expected)
    }

    @Test func lowResolutionTwinDoesNotHideOrMislabelTheHiDPIDefault() {
        let standard = mode(1920, 1080)
        let low = mode(1920, 1080, scale: 1)
        for saved in [low, normal] {
            let display = Display(name: "4K", builtIn: false, main: true, vendor: 1, model: 1, serial: 1,
                                  mode: saved, choices: [normal, standard, low], defaultMode: standard)
            let options = display.pickerModes(current: low)
            #expect(options == [normal, standard, low])
            #expect(display.pickerTitle(for: low) == "1920 × 1080 (1×)")
            #expect(display.pickerTitle(for: standard) == "1920 × 1080 (Default)")
            #expect(display.offered == saved)
            if saved == low { #expect(display.pickerModes(current: nil) == options) }
        }
    }

    @Test func pickerPinsExceptionsAndPreservesTheCurrentRate() {
        let current = mode(1280, 800, hz: 100, scale: 1)
        let saved = mode(960, 600, hz: 60)
        let sizes = [3200, 2880, 2560, 2304, 2048, 1920, 1600]
        let fast = sizes.map { mode($0, $0 * 9 / 16, hz: 120) }
        let matching = sizes.map { mode($0, $0 * 9 / 16, hz: 100) }
        let display = Display(name: "External", builtIn: false, main: true, vendor: 1, model: 1, serial: 1,
                              mode: saved, choices: fast + matching + [saved, current], defaultMode: normal)
        let options = display.pickerModes(current: current)
        #expect(options == Array(matching.prefix(5)) + [current, saved])
        #expect(display.pickerModes(current: nil) == Array(fast.prefix(5)) + [saved])
    }

    @Test func importedRefreshRateSurvivesPickerFilteringAndRestart() throws {
        let imported = mode(1920, 1080, hz: 100, scale: 1)
        let other = mode(1920, 1080, hz: 120, scale: 1)
        let display = Display(name: lg.name, builtIn: false, main: false, vendor: lg.vendor, model: lg.model,
                              serial: lg.serial, mode: other, choices: [large, normal, other, imported], defaultMode: normal)
        let trigger = LegacyRule.Trigger(builtIn: false, main: nil, vendor: lg.vendor, model: lg.model,
                                         serial: lg.serial, displayName: lg.name)
        let assignment = LegacyRule.Assignment(id: UUID(), target: .triggerDisplay, mode: imported)
        let legacy = LegacyRule(id: UUID(), name: "Desk", isEnabled: true, trigger: trigger,
                                assignments: [assignment], createdAt: .now, updatedAt: .now)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        try sandbox.write(encoder.encode([legacy]), at: "ojos/automations.json")
        screens.displays = [display]
        let saved = try #require(start().current?.displays.first)
        #expect(screens.displays.first?.mode == imported)
        #expect(saved.pickerModes(current: other).filter { $0.width == 1920 } == [imported])
        #expect(start().current?.displays.first?.mode == imported)
    }

    @Test(arguments: ["MacBook Pro", "MacBook Air", "iMac"])
    func soloNameUsesTheModelUnlessRenamed(_ product: String) throws {
        screens.displays = [Display(name: "Retina", builtIn: true, main: true, vendor: 1, model: 1, serial: 0,
                                    mode: panel, choices: [panel], macName: product)]
        let model = start()
        let solo = try #require(model.current)
        #expect(model.name(of: solo) == "This \(product)")
        model.beginRename(solo)
        model.nameDraft = "MacBook Pro on its own"
        model.finishRename()
        #expect(start().name(of: solo) == "MacBook Pro on its own")
    }

    private func fixture() throws -> Data {
        let url = try #require(Bundle.module.url(forResource: "automations", withExtension: "json"))
        return try Data(contentsOf: url)
    }
}
