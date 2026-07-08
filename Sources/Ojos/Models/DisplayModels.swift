import Foundation

struct DisplaySnapshot: Identifiable, Hashable {
    var id: UInt32
    var displayName: String
    var builtIn: Bool
    var main: Bool
    var online: Bool
    var vendor: UInt32
    var model: UInt32
    var serial: UInt32
    var bounds: DisplayBounds
    var currentMode: DisplayMode?
    var modes: [DisplayMode]

    var matcher: DisplayMatcher {
        DisplayMatcher(
            builtIn: builtIn,
            main: nil,
            vendor: builtIn ? nil : vendor,
            model: builtIn ? nil : model,
            serial: builtIn ? nil : serial,
            displayName: displayName
        )
    }
}

struct DisplayBounds: Codable, Hashable {
    var x: Int
    var y: Int
    var width: Int
    var height: Int
}

struct DisplayMatcher: Codable, Hashable {
    var builtIn: Bool?
    var main: Bool?
    var vendor: UInt32?
    var model: UInt32?
    var serial: UInt32?
    var displayName: String?

    func matches(_ display: DisplaySnapshot) -> Bool {
        if let builtIn, builtIn != display.builtIn { return false }
        if let main, main != display.main { return false }
        if let vendor, vendor != display.vendor { return false }
        if let model, model != display.model { return false }
        if let serial, serial != display.serial { return false }
        return true
    }
}

struct DisplayMode: Codable, Hashable, Identifiable {
    var width: Int
    var height: Int
    var pixelWidth: Int
    var pixelHeight: Int
    var refreshRate: Double

    var id: String { matcher.id }
    var matcher: DisplayModeMatcher {
        DisplayModeMatcher(
            width: width,
            height: height,
            pixelWidth: pixelWidth,
            pixelHeight: pixelHeight,
            refreshRate: refreshRate,
            requireHiDPI: isHiDPI
        )
    }

    var isHiDPI: Bool {
        pixelWidth > width || pixelHeight > height
    }
}

struct DisplayModeMatcher: Codable, Hashable, Identifiable {
    var width: Int
    var height: Int
    var pixelWidth: Int?
    var pixelHeight: Int?
    var refreshRate: Double?
    var requireHiDPI: Bool?

    var id: String {
        let pixel = "\(pixelWidth ?? 0)x\(pixelHeight ?? 0)"
        let refresh = refreshRate.map { String(format: "%.2f", $0) } ?? "any"
        return "\(width)x\(height)-\(pixel)-\(refresh)-\(requireHiDPI == true ? "hidpi" : "any")"
    }

    func matches(_ mode: DisplayMode) -> Bool {
        if width != mode.width || height != mode.height { return false }
        if let pixelWidth, pixelWidth != mode.pixelWidth { return false }
        if let pixelHeight, pixelHeight != mode.pixelHeight { return false }
        if let refreshRate, abs(refreshRate - mode.refreshRate) > 0.05 { return false }
        if requireHiDPI == true, !mode.isHiDPI { return false }
        return true
    }
}

enum AssignmentTarget: String, Codable, CaseIterable, Identifiable {
    case triggerDisplay
    case builtInDisplay
    case mainDisplay

    var id: String { rawValue }

    var title: String {
        switch self {
        case .triggerDisplay:
            return "Attached display"
        case .builtInDisplay:
            return "MacBook display"
        case .mainDisplay:
            return "Current main display"
        }
    }
}

struct ResolutionAssignment: Codable, Identifiable, Hashable {
    var id: UUID
    var target: AssignmentTarget
    var mode: DisplayModeMatcher
}

struct DisplayAutomation: Codable, Identifiable, Hashable {
    var id: UUID
    var name: String
    var isEnabled: Bool
    var trigger: DisplayMatcher
    var assignments: [ResolutionAssignment]
    var createdAt: Date
    var updatedAt: Date
}

struct ApplyReport: Hashable {
    var applied: [String] = []
    var skipped: [String] = []
    var failures: [String] = []

    var summary: String {
        if !failures.isEmpty {
            if failures.count == 1 {
                return failures[0]
            }

            return "\(failures.count) settings need attention"
        }

        if !applied.isEmpty {
            if applied.count == 1 {
                return "Applied \(applied[0])"
            }

            return "Applied \(applied.count) display settings"
        }

        if !skipped.isEmpty {
            return "Waiting for a matching monitor"
        }

        return "No matching automations"
    }
}
