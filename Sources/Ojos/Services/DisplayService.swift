import CoreGraphics
import Foundation

enum DisplayServiceError: Error, LocalizedError {
    case noMatchingMode(DisplayModeMatcher, UInt32)
    case beginConfigurationFailed(CGError)
    case configureDisplayFailed(CGError)
    case completeConfigurationFailed(CGError)

    var errorDescription: String? {
        switch self {
        case .noMatchingMode(let mode, let displayID):
            return "Display \(displayID) does not expose \(DisplayFormatting.matcherModeTitle(mode))."
        case .beginConfigurationFailed(let error):
            return "Could not start display configuration: \(error.rawValue)."
        case .configureDisplayFailed(let error):
            return "Could not configure display mode: \(error.rawValue)."
        case .completeConfigurationFailed(let error):
            return "Could not complete display configuration: \(error.rawValue)."
        }
    }
}

final class DisplayService {
    func activeDisplays() -> [DisplaySnapshot] {
        let maxDisplays: UInt32 = 32
        let displayIDs = UnsafeMutablePointer<CGDirectDisplayID>.allocate(capacity: Int(maxDisplays))
        defer { displayIDs.deallocate() }

        var count: UInt32 = 0
        CGGetActiveDisplayList(maxDisplays, displayIDs, &count)

        return (0..<Int(count)).map { index in
            let id = displayIDs[index]
            let currentMode = CGDisplayCopyDisplayMode(id).map(makeDisplayMode)
            let modes = availableModes(for: id)
            let bounds = CGDisplayBounds(id)

            return DisplaySnapshot(
                id: id,
                displayName: displayName(for: id),
                builtIn: CGDisplayIsBuiltin(id) != 0,
                main: CGDisplayIsMain(id) != 0,
                online: CGDisplayIsOnline(id) != 0,
                vendor: CGDisplayVendorNumber(id),
                model: CGDisplayModelNumber(id),
                serial: CGDisplaySerialNumber(id),
                bounds: DisplayBounds(
                    x: Int(bounds.origin.x),
                    y: Int(bounds.origin.y),
                    width: Int(bounds.width),
                    height: Int(bounds.height)
                ),
                currentMode: currentMode,
                modes: modes
            )
        }
    }

    func apply(_ modeMatcher: DisplayModeMatcher, to display: DisplaySnapshot) throws {
        let mode = try findMode(modeMatcher, on: display)

        if let currentMode = display.currentMode, modeMatcher.matches(currentMode) {
            return
        }

        var configuration: CGDisplayConfigRef?
        let beginResult = CGBeginDisplayConfiguration(&configuration)
        guard beginResult == .success, let configuration else {
            throw DisplayServiceError.beginConfigurationFailed(beginResult)
        }

        let configureResult = CGConfigureDisplayWithDisplayMode(configuration, display.id, mode, nil)
        guard configureResult == .success else {
            CGCancelDisplayConfiguration(configuration)
            throw DisplayServiceError.configureDisplayFailed(configureResult)
        }

        let completeResult = CGCompleteDisplayConfiguration(configuration, .permanently)
        guard completeResult == .success else {
            throw DisplayServiceError.completeConfigurationFailed(completeResult)
        }
    }

    func findMode(_ modeMatcher: DisplayModeMatcher, on display: DisplaySnapshot) throws -> CGDisplayMode {
        let modes = rawModes(for: display.id)
        let matches = modes.filter { rawMode in
            let mode = makeDisplayMode(rawMode)
            return modeMatcher.matches(mode)
        }

        guard let match = matches.sorted(by: modeSort).first else {
            throw DisplayServiceError.noMatchingMode(modeMatcher, display.id)
        }

        return match
    }

    private func availableModes(for displayID: CGDirectDisplayID) -> [DisplayMode] {
        var seen = Set<String>()
        var unique: [DisplayMode] = []

        for mode in rawModes(for: displayID).map(makeDisplayMode).sorted(by: displayModeSort) {
            if seen.insert(mode.id).inserted {
                unique.append(mode)
            }
        }

        return unique
    }

    private func rawModes(for displayID: CGDirectDisplayID) -> [CGDisplayMode] {
        let options = [kCGDisplayShowDuplicateLowResolutionModes as String: true] as CFDictionary
        return (CGDisplayCopyAllDisplayModes(displayID, options) as? [CGDisplayMode]) ?? []
    }

    private func makeDisplayMode(_ mode: CGDisplayMode) -> DisplayMode {
        DisplayMode(
            width: mode.width,
            height: mode.height,
            pixelWidth: mode.pixelWidth,
            pixelHeight: mode.pixelHeight,
            refreshRate: mode.refreshRate
        )
    }

    private func displayName(for displayID: CGDirectDisplayID) -> String {
        if CGDisplayIsBuiltin(displayID) != 0 {
            return "MacBook Display"
        }

        let vendor = CGDisplayVendorNumber(displayID)
        let model = CGDisplayModelNumber(displayID)

        if vendor == 7789, model == 23709 {
            return "LG UltraFine"
        }

        return "External Display \(vendor)-\(model)"
    }

    private func displayModeSort(_ left: DisplayMode, _ right: DisplayMode) -> Bool {
        if left.width != right.width { return left.width < right.width }
        if left.height != right.height { return left.height < right.height }
        if left.isHiDPI != right.isHiDPI { return left.isHiDPI && !right.isHiDPI }
        if left.pixelWidth != right.pixelWidth { return left.pixelWidth < right.pixelWidth }
        if left.pixelHeight != right.pixelHeight { return left.pixelHeight < right.pixelHeight }
        return left.refreshRate > right.refreshRate
    }

    private func modeSort(_ left: CGDisplayMode, _ right: CGDisplayMode) -> Bool {
        if left.refreshRate != right.refreshRate { return left.refreshRate > right.refreshRate }
        if left.pixelWidth != right.pixelWidth { return left.pixelWidth > right.pixelWidth }
        return left.pixelHeight > right.pixelHeight
    }
}
