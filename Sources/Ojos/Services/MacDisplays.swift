import AppKit
import CoreGraphics
import IOKit.graphics
import OjosCore

@MainActor
final class MacDisplays: DisplayController {
    private var observers: [NSObjectProtocol] = []
    private let macName: String? = {
        let product = IORegistryEntryFromPath(kIOMainPortDefault, "IODeviceTree:/product")
        guard product != 0 else { return nil }
        defer { IOObjectRelease(product) }
        guard let data = IORegistryEntryCreateCFProperty(product, "product-name" as CFString, kCFAllocatorDefault, 0)?
            .takeRetainedValue() as? Data else { return nil }
        let name = String(decoding: data.prefix { $0 != 0 }, as: UTF8.self).components(separatedBy: " (")[0]
        return name.isEmpty ? nil : name
    }()

    func watch(_ changed: @escaping @MainActor (Bool) -> Void) {
        observers.append(NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { _ in MainActor.assumeIsolated { changed(false) } })
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification] {
            observers.append(NSWorkspace.shared.notificationCenter.addObserver(
                forName: name, object: nil, queue: .main
            ) { _ in MainActor.assumeIsolated { changed(true) } })
        }
    }

    func read() throws -> [Display] {
        try active().map { id in
            guard let current = CGDisplayCopyDisplayMode(id) else {
                throw OjosError("Waiting for macOS to report the current resolution.")
            }
            let screen = NSScreen.screens.first {
                $0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? UInt32 == id
            }
            let builtIn = CGDisplayIsBuiltin(id) != 0
            let vendor = CGDisplayVendorNumber(id)
            let model = CGDisplayModelNumber(id)
            let fallback = builtIn ? "MacBook display" : "External Display \(vendor)-\(model)"
            let modes = rawModes(id)
            let choices = Set((modes + [current]).map(Mode.init)).sorted(by: Mode.preferred)
            let standard = modes.first { $0.ioFlags & UInt32(kDisplayModeDefaultFlag) != 0 }
            return Display(name: screen?.localizedName ?? fallback, builtIn: builtIn, main: CGDisplayIsMain(id) != 0,
                           vendor: vendor, model: model, serial: CGDisplaySerialNumber(id), mode: Mode(current),
                           choices: choices, defaultMode: standard.map(Mode.init), macName: builtIn ? macName : nil)
        }.sorted { lhs, rhs in
            if lhs.builtIn != rhs.builtIn { return !lhs.builtIn }
            return lhs.id < rhs.id
        }
    }

    func apply(_ changes: [Display], to setup: Setup.ID) throws {
        let ids = try active()
        let pairs = ids.map { id in
            let key = Display.identity(builtIn: CGDisplayIsBuiltin(id) != 0, vendor: CGDisplayVendorNumber(id),
                                       model: CGDisplayModelNumber(id), serial: CGDisplaySerialNumber(id))
            return (key, id)
        }
        guard pairs.count == setup.count, Set(pairs.map(\.0)) == setup else {
            throw OjosError("The connected displays changed. Try again.")
        }
        let requests = try changes.map { target in
            guard let id = pairs.first(where: { $0.0 == target.id })?.1,
                  let mode = rawModes(id).first(where: { target.mode.matches(Mode($0)) }) else {
                throw OjosError("\(target.name) no longer offers \(target.mode.resolution).")
            }
            return (id, mode)
        }
        var config: CGDisplayConfigRef?
        let start = CGBeginDisplayConfiguration(&config)
        guard start == .success, let config else {
            throw OjosError("Couldn’t start display configuration (\(start.rawValue)).")
        }
        for (id, mode) in requests {
            let result = CGConfigureDisplayWithDisplayMode(config, id, mode, nil)
            guard result == .success else {
                CGCancelDisplayConfiguration(config)
                throw OjosError("Couldn’t set the resolution (\(result.rawValue)).")
            }
        }
        let result = CGCompleteDisplayConfiguration(config, .permanently)
        guard result == .success else {
            throw OjosError("Couldn’t finish display configuration (\(result.rawValue)).")
        }
    }

    private func active() throws -> [CGDirectDisplayID] {
        var ids = [CGDirectDisplayID](repeating: 0, count: 32)
        var count: UInt32 = 0
        guard CGGetActiveDisplayList(UInt32(ids.count), &ids, &count) == .success else {
            throw OjosError("Couldn’t read the connected displays.")
        }
        return Array(ids.prefix(Int(count)))
    }

    private func rawModes(_ id: CGDirectDisplayID) -> [CGDisplayMode] {
        let options = [kCGDisplayShowDuplicateLowResolutionModes as String: true] as CFDictionary
        let modes = CGDisplayCopyAllDisplayModes(id, options) as? [CGDisplayMode] ?? []
        return modes.filter { $0.isUsableForDesktopGUI() }
    }
}

private extension Mode {
    init(_ raw: CGDisplayMode) {
        self.init(width: raw.width, height: raw.height, pixelWidth: raw.pixelWidth,
                  pixelHeight: raw.pixelHeight, refreshRate: raw.refreshRate)
    }
}
