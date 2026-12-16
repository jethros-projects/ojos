import Foundation
import Observation

package enum LoginStatus {
    case off, missingRecord, enabled, approval, unavailable

    var canRegister: Bool { self == .off || self == .missingRecord }
}

@MainActor
package protocol LoginService {
    var status: LoginStatus { get }
    func register() throws
    func unregister() throws
    func openSettings()
}

@MainActor @Observable
package final class LoginItem {
    private let service: any LoginService
    private let defaults: UserDefaults
    private let home: URL
    private let key = "configuredLoginItem"
    package private(set) var status: LoginStatus
    package private(set) var errorMessage: String?

    package init(service: any LoginService, home: URL, defaults: UserDefaults) {
        self.service = service
        self.defaults = defaults
        self.home = home
        status = service.status
        configure(enabled: !defaults.bool(forKey: key) && status.canRegister ? true : nil)
    }

    package func refresh() { status = service.status }
    package func openSettings() { service.openSettings() }

    package func configure(enabled: Bool?) {
        do {
            try retireAgent()
            if enabled == true, service.status.canRegister { try service.register() }
            if enabled == false, service.status == .enabled { try service.unregister() }
            if service.status != .unavailable { defaults.set(true, forKey: key) }
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
        refresh()
    }

    private func retireAgent() throws {
        let label = "com.jethrosprojects.ojos"
        let file = home.appending(path: "Library/LaunchAgents/\(label).plist")
        let data: Data
        do { data = try Data(contentsOf: file) } catch CocoaError.fileReadNoSuchFile { return }
        let plist = try PropertyListSerialization.propertyList(from: data, format: nil)
        guard let contents = plist as? [String: Any], contents.count == 3, contents["Label"] as? String == label,
              let arguments = contents["ProgramArguments"] as? [String], arguments.count == 2,
              arguments[0] == "/usr/bin/open", arguments[1].hasSuffix("/Ojos.app"),
              contents["RunAtLoad"] as? Bool == true else {
            throw OjosError("Check the existing login item at \(file.path). Ojos left it in place.")
        }
        let directory = home.appending(path: ".config/ojos")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try FileManager.default.moveItem(at: file, to: directory.appending(path: "\(label)-\(UUID()).plist.bak"))
    }
}
