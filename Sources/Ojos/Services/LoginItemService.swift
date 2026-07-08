import Foundation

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
    }

    func uninstall() throws {
        guard FileManager.default.fileExists(atPath: AppPaths.loginAgentURL.path) else { return }
        try FileManager.default.removeItem(at: AppPaths.loginAgentURL)
    }
}
