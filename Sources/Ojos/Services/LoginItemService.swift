import Foundation
import Darwin

enum LoginItemServiceError: Error, LocalizedError {
    case missingBundle

    var errorDescription: String? {
        switch self {
        case .missingBundle:
            return "The app must be launched from its .app bundle before it can install a login item."
        }
    }
}

final class LoginItemService {
    func isInstalled() -> Bool {
        FileManager.default.fileExists(atPath: AppPaths.loginAgentURL.path)
    }

    func install(bundleURL: URL = Bundle.main.bundleURL) throws {
        guard bundleURL.pathExtension == "app" else {
            throw LoginItemServiceError.missingBundle
        }

        let launchAgentsURL = AppPaths.loginAgentURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: launchAgentsURL, withIntermediateDirectories: true)

        let escapedPath = bundleURL.path
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")

        let plist = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
          "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
          <key>Label</key>
          <string>com.jethrosprojects.ojos</string>
          <key>ProgramArguments</key>
          <array>
            <string>/usr/bin/open</string>
            <string>\(escapedPath)</string>
          </array>
          <key>RunAtLoad</key>
          <true/>
        </dict>
        </plist>
        """

        try plist.data(using: .utf8)?.write(to: AppPaths.loginAgentURL, options: [.atomic])
        reloadLaunchAgent()
    }

    func uninstall() throws {
        guard FileManager.default.fileExists(atPath: AppPaths.loginAgentURL.path) else { return }
        _ = runLaunchctl(["bootout", serviceIdentifier])
        try FileManager.default.removeItem(at: AppPaths.loginAgentURL)
    }

    private var serviceIdentifier: String {
        "gui/\(getuid())/com.jethrosprojects.ojos"
    }

    private func reloadLaunchAgent() {
        _ = runLaunchctl(["bootout", serviceIdentifier])
        _ = runLaunchctl(["bootstrap", "gui/\(getuid())", AppPaths.loginAgentURL.path])
        _ = runLaunchctl(["enable", serviceIdentifier])
    }

    @discardableResult
    private func runLaunchctl(_ arguments: [String]) -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        process.arguments = arguments
        process.standardOutput = Pipe()
        process.standardError = Pipe()

        do {
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus == 0
        } catch {
            return false
        }
    }
}
