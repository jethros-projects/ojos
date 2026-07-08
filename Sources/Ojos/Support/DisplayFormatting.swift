import Foundation

enum DisplayFormatting {
    static func displayIdentity(_ display: DisplaySnapshot) -> String {
        if display.builtIn {
            return "Built-in"
        }

        return "Vendor \(display.vendor) · Model \(display.model) · Serial \(display.serial)"
    }

    static func matcherIdentity(_ matcher: DisplayMatcher) -> String {
        if let displayName = matcher.displayName, !displayName.isEmpty {
            return displayName
        }

        if matcher.builtIn == true {
            return "MacBook display"
        }

        let vendor = matcher.vendor.map(String.init) ?? "*"
        let model = matcher.model.map(String.init) ?? "*"
        let serial = matcher.serial.map(String.init) ?? "*"
        return "Vendor \(vendor) · Model \(model) · Serial \(serial)"
    }

    static func modeTitle(_ mode: DisplayMode) -> String {
        "\(mode.width) x \(mode.height)"
    }

    static func modeSubtitle(_ mode: DisplayMode) -> String {
        let refresh = String(format: "%.0fHz", mode.refreshRate)
        let density = mode.isHiDPI ? "Retina" : "low resolution"
        return "\(density) · \(mode.pixelWidth) x \(mode.pixelHeight) backing pixels · \(refresh)"
    }

    static func modePickerTitle(_ mode: DisplayMode) -> String {
        let refresh = String(format: "%.0fHz", mode.refreshRate)
        let density = mode.isHiDPI ? "Retina" : "low res"
        return "\(mode.width) x \(mode.height) @ \(refresh) · \(density)"
    }

    static func matcherModeTitle(_ matcher: DisplayModeMatcher) -> String {
        let refresh = matcher.refreshRate.map { String(format: "%.0fHz", $0) } ?? "any Hz"
        return "\(matcher.width) x \(matcher.height) @ \(refresh)"
    }

    static func matcherModeDetail(_ matcher: DisplayModeMatcher) -> String {
        var details: [String] = []

        if matcher.requireHiDPI == true {
            details.append("Retina")
        }

        if let pixelWidth = matcher.pixelWidth, let pixelHeight = matcher.pixelHeight {
            details.append("\(pixelWidth) x \(pixelHeight) backing pixels")
        }

        return details.joined(separator: " · ")
    }
}

enum AppPaths {
    static var configDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".config/ojos", isDirectory: true)
    }

    static var automationsURL: URL {
        configDirectory.appendingPathComponent("automations.json")
    }

    static var legacyAutomationsURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".config/display-automations/automations.json")
    }

    static var legacyWatcherURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".config/display-resolution-watcher/config.json")
    }

    static var loginAgentURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/com.jethrosprojects.ojos.plist")
    }
}
