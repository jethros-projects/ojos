import Foundation

package struct Mode: Codable, Hashable {
    package let width: Int
    package let height: Int
    package let pixelWidth: Int?
    package let pixelHeight: Int?
    package let refreshRate: Double?
    let requireHiDPI: Bool?

    package init(width: Int, height: Int, pixelWidth: Int, pixelHeight: Int, refreshRate: Double) {
        self.width = width
        self.height = height
        self.pixelWidth = pixelWidth
        self.pixelHeight = pixelHeight
        self.refreshRate = refreshRate
        requireHiDPI = pixelWidth > width || pixelHeight > height
    }

    var valid: Bool {
        width > 0 && height > 0 && (pixelWidth ?? width) > 0 && (pixelHeight ?? height) > 0
            && (refreshRate ?? 0) >= 0
    }

    package func matches(_ other: Mode) -> Bool {
        if width != other.width || height != other.height { return false }
        if let pixelWidth, pixelWidth != other.pixelWidth { return false }
        if let pixelHeight, pixelHeight != other.pixelHeight { return false }
        if let refreshRate, abs(refreshRate - (other.refreshRate ?? -1)) > 0.05 { return false }
        return requireHiDPI != true || other.requireHiDPI == true
    }

    package static func preferred(_ lhs: Mode, _ rhs: Mode) -> Bool {
        (lhs.width, lhs.height, lhs.refreshRate ?? 0, lhs.pixelWidth ?? 0, lhs.pixelHeight ?? 0)
            > (rhs.width, rhs.height, rhs.refreshRate ?? 0, rhs.pixelWidth ?? 0, rhs.pixelHeight ?? 0)
    }

    package var resolution: String { "\(width) × \(height)" }

    fileprivate func sameSizeAndScale(as other: Mode) -> Bool {
        width == other.width && height == other.height && requireHiDPI == other.requireHiDPI
    }

    package var title: String {
        var text = resolution
        if let refreshRate, refreshRate > 0 {
            text += " · \(refreshRate.formatted(.number.precision(.fractionLength(0...2)))) Hz"
        }
        if requireHiDPI == false { text += " (1×)" }
        return text
    }
}

package struct Display: Codable, Identifiable, Equatable {
    package let name: String
    fileprivate let macName: String?
    package let builtIn: Bool
    package let main: Bool
    package let vendor: UInt32
    package let model: UInt32
    package let serial: UInt32
    package var mode: Mode
    package let choices: [Mode]
    package let defaultMode: Mode?
    package var origin: DisplayOrigin?

    package init(name: String, builtIn: Bool, main: Bool, vendor: UInt32, model: UInt32, serial: UInt32,
                 mode: Mode, choices: [Mode], defaultMode: Mode? = nil, macName: String? = nil,
                 origin: DisplayOrigin? = nil) {
        self.name = name
        self.macName = macName
        self.builtIn = builtIn
        self.main = main
        self.vendor = vendor
        self.model = model
        self.serial = serial
        self.mode = mode
        self.choices = choices
        self.defaultMode = defaultMode
        self.origin = origin
    }

    package static func identity(builtIn: Bool, vendor: UInt32, model: UInt32, serial: UInt32) -> String {
        builtIn ? "builtin" : "\(vendor):\(model):\(serial)"
    }

    package var id: String { Self.identity(builtIn: builtIn, vendor: vendor, model: model, serial: serial) }
    package var offered: Mode? { choices.first { $0 == mode } ?? choices.first(where: mode.matches) }
    package var shortName: String {
        guard builtIn else { return name }
        return macName ?? "Built-in display"
    }

    package func pickerModes(current: Mode?) -> [Mode] {
        let reference = defaultMode ?? current ?? offered ?? mode
        let aspect = Double(reference.width) / Double(reference.height)
        let candidates = choices.filter {
            $0.requireHiDPI == reference.requireHiDPI &&
                abs(Double($0.width) / Double($0.height) / aspect - 1) < 0.01
        }
        let rate = (current ?? mode).refreshRate
        let resolutions = Dictionary(grouping: candidates, by: \.resolution).values.compactMap { modes in
            modes.first { $0.refreshRate == rate } ?? modes.min(by: Mode.preferred)
        }.sorted(by: Mode.preferred)
        let center = resolutions.firstIndex { $0.resolution == reference.resolution } ?? 0
        let start = max(0, min(center - 2, resolutions.count - 5))
        var result = Array(resolutions.dropFirst(start).prefix(5))
        for pinned in [current, offered].compactMap({ $0 }) {
            result.removeAll { $0.sameSizeAndScale(as: pinned) }
            result.append(pinned)
        }
        return result.sorted(by: Mode.preferred)
    }

    package func pickerTitle(for choice: Mode) -> String {
        var title = choice.resolution
        if choice.requireHiDPI == false, choices.contains(where: {
            $0.width == choice.width && $0.height == choice.height && $0.requireHiDPI == true
        }) {
            title += " (1×)"
        }
        if let defaultMode, choice.sameSizeAndScale(as: defaultMode) { title += " (Default)" }
        return title
    }
}

package struct Setup: Codable, Identifiable, Equatable {
    package typealias ID = Set<Display.ID>
    package var displays: [Display]
    package var automatic = true
    package var id: ID { Set(displays.map(\.id)) }

    package var name: String {
        let external = displays.filter { !$0.builtIn }.map(\.name)
        if external.isEmpty { return "This \(displays.first?.macName ?? "Mac")" }
        return external.joined(separator: " + ")
    }

    package subscript(_ id: Display.ID) -> Display? { displays.first { $0.id == id } }

    package var unavailable: Display? { displays.first { $0.offered == nil } }

    func refreshed(with live: Setup) -> Setup {
        var result = live
        result.automatic = automatic
        for i in result.displays.indices {
            if let wanted = self[result.displays[i].id] {
                result.displays[i].mode = wanted.mode
                result.displays[i].origin = wanted.origin
            }
        }
        return result
    }

    package func differences(from live: Setup) -> [Display] {
        displays.filter { wanted in
            guard let actual = live[wanted.id] else { return false }
            return !wanted.mode.matches(actual.mode)
        }
    }
}

package enum SetupState: String {
    case new = "Not saved yet"
    case match = "In use"
    case changed = "Changed since saved"
    case problem = "Needs attention"
    case away = "Not in use"

    package func sentence(connected: Bool, automatic: Bool) -> String {
        switch self {
        case .new: "Connected now. Not saved yet."
        case .match: "Connected now. Your displays match this setup."
        case .changed: "Connected now. Your displays have changed since you saved it."
        case .problem:
            (connected ? "Connected now. " : "Not in use right now. ") + "A saved resolution isn’t available any more."
        case .away:
            "Not in use right now. " + (automatic
                ? "Ojos restores it the next time these displays connect." : "Automatic restore is off.")
        }
    }
}
