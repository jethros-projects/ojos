import Foundation
import Observation

package enum LoginStatus {
    case off, missingRecord, enabled, approval, unavailable

    var canRegister: Bool { self == .off || self == .missingRecord }
}

@MainActor
package protocol LoginService {
    var status: LoginStatus { get throws }
    func register() throws
    func unregister() throws
    func openSettings()
}

@MainActor @Observable
package final class LoginItem {
    private let service: any LoginService
    private let defaults: UserDefaults
    private let home: URL
    private let key = "configuredLoginAgent"
    package private(set) var status: LoginStatus = .off
    package private(set) var errorMessage: String?

    package init(service: any LoginService, home: URL, defaults: UserDefaults,
                 previousStatus: () -> LoginStatus = { .off }, unregisterPrevious: () throws -> Void = {}) {
        self.service = service
        self.defaults = defaults
        self.home = home
        let first = !defaults.bool(forKey: key)
        let migrating = first && defaults.bool(forKey: "configuredLoginItem")
        let previous = migrating ? previousStatus() : nil
        let enable = first && (!migrating || previous == .enabled)
        configure(enabled: enable ? true : nil)
        if errorMessage == nil, status != .unavailable,
           (status == .enabled && previous == .enabled) || previous == .missingRecord {
            try? unregisterPrevious()
        }
    }

    package func refresh() {
        do { status = try service.status }
        catch {
            status = .unavailable
            errorMessage = error.localizedDescription
        }
    }
    package func openSettings() { service.openSettings() }

    package func configure(enabled: Bool?) {
        do {
            let current = try service.status
            if enabled == false {
                if current == .enabled { try service.unregister() }
            } else {
                try retireAgent()
                if current == .enabled || (enabled == true && current.canRegister) { try service.register() }
            }
            if current != .unavailable { defaults.set(true, forKey: key) }
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
        refresh()
    }

    private func retireAgent() throws {
        let label = "com.jethrosprojects.ojos"
        let file = home.appending(path: "Library/LaunchAgents/\(label).plist")
        guard let contents = try readAgent(file) else { return }
        guard contents.count == 3, contents["Label"] as? String == label,
              let arguments = contents["ProgramArguments"] as? [String], arguments.count == 2,
              arguments[0] == "/usr/bin/open", arguments[1].hasPrefix("/"), arguments[1].hasSuffix("/Ojos.app") else {
            throw OjosError("Check the existing login item at \(file.path). Ojos left it in place.")
        }
        let directory = home.appending(path: ".config/ojos")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try FileManager.default.moveItem(at: file, to: directory.appending(path: "\(label)-\(UUID()).plist.bak"))
    }
}
