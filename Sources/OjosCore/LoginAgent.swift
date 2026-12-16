import Foundation

@MainActor
package struct LoginAgent: LoginService {
    private let label = "com.jethrosprojects.ojos.login"
    private let file: URL
    private let app: URL
    private let showSettings: () -> Void

    package init(home: URL, app: URL, openSettings: @escaping () -> Void) {
        file = home.appending(path: "Library/LaunchAgents/\(label).plist")
        self.app = app
        showSettings = openSettings
    }

    package var status: LoginStatus {
        get throws {
            guard app.pathExtension == "app" else { return .unavailable }
            return try installedPath() == nil ? .off : .enabled
        }
    }

    package func register() throws {
        guard app.pathExtension == "app" else { throw OjosError("Open Ojos from its app bundle.") }
        let previous = try installedPath()
        guard previous != app.path else { return }
        let data = try PropertyListSerialization.data(fromPropertyList: contents(for: app.path), format: .xml, options: 0)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: file, options: previous == nil ? .withoutOverwriting : .atomic)
    }

    package func unregister() throws {
        if try installedPath() != nil { try FileManager.default.removeItem(at: file) }
    }

    package func openSettings() { showSettings() }

    private func contents(for path: String) -> [String: Any] {
        ["Label": label, "ProgramArguments": ["/usr/bin/open", "-g", path],
         "RunAtLoad": true, "LimitLoadToSessionType": "Aqua",
         "AssociatedBundleIdentifiers": ["com.jethrosprojects.ojos"]]
    }

    private func installedPath() throws -> String? {
        guard let plist = try readAgent(file) else { return nil }
        guard let arguments = plist["ProgramArguments"] as? [String], let path = arguments.last,
              path.hasPrefix("/"), path.hasSuffix(".app"), (plist as NSDictionary).isEqual(to: contents(for: path))
        else { throw OjosError("Unrecognized login item at \(file.path). Ojos left it in place.") }
        return path
    }
}

func readAgent(_ file: URL) throws -> [String: Any]? {
    let attributes: [FileAttributeKey: Any]
    do { attributes = try FileManager.default.attributesOfItem(atPath: file.path) }
    catch CocoaError.fileReadNoSuchFile { return nil }
    guard attributes[.type] as? FileAttributeType == .typeRegular,
          let plist = try PropertyListSerialization.propertyList(from: Data(contentsOf: file), format: nil) as? [String: Any],
          let run = plist["RunAtLoad"] as? NSNumber, CFGetTypeID(run) == CFBooleanGetTypeID(), run.boolValue
    else { throw OjosError("Check the login item at \(file.path). Ojos left it in place.") }
    return plist
}
