import Foundation
import Testing
@testable import OjosCore

@MainActor
private final class Login: LoginService {
    var status = LoginStatus.off
    var attempts = 0
    var fail = false
    func register() throws {
        attempts += 1
        if fail { throw OjosError("Denied") }
        status = .enabled
    }
    func unregister() { status = .off }
    func openSettings() {}
}

@MainActor
struct LoginTests {
    private let sandbox = Sandbox()
    private let service = Login()
    private let suite = UUID().uuidString
    private let agent = "Library/LaunchAgents/com.jethrosprojects.ojos.plist"
    private let currentAgent = "Library/LaunchAgents/com.jethrosprojects.ojos.login.plist"

    private func diskService(_ path: String = "/Applications/Ojos.app") -> LoginAgent {
        LoginAgent(home: sandbox.root, app: URL(filePath: path), openSettings: {})
    }

    @Test func userAgentTracksTheAppAndTheSwitchTracksTheFile() throws {
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let url = sandbox.root.appending(path: currentAgent)
        let app = "/Applications/Research & Design/Ojos.app"
        let first = LoginItem(service: diskService(app), home: sandbox.root, defaults: defaults)
        #expect(first.status == .enabled)
        let data = try Data(contentsOf: url)
        let plist = try #require(try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
        #expect(plist["Label"] as? String == "com.jethrosprojects.ojos.login")
        #expect(plist["RunAtLoad"] as? Bool == true)
        #expect(plist["LimitLoadToSessionType"] as? String == "Aqua")
        #expect(plist["ProgramArguments"] as? [String] == ["/usr/bin/open", "-g", app])
        #expect(!FileManager.default.fileExists(atPath: sandbox.root.appending(path: agent).path))
        let rebuilt = LoginItem(service: diskService(app), home: sandbox.root, defaults: defaults)
        #expect(rebuilt.status == .enabled)
        #expect(try Data(contentsOf: url) == data)
        let moved = LoginItem(service: diskService(), home: sandbox.root, defaults: defaults)
        #expect(moved.status == .enabled)
        #expect(try readAgent(url)?["ProgramArguments"] as? [String] == ["/usr/bin/open", "-g", "/Applications/Ojos.app"])
        moved.configure(enabled: false)
        #expect(!FileManager.default.fileExists(atPath: url.path))
        let restart = LoginItem(service: diskService(app), home: sandbox.root, defaults: defaults)
        #expect(restart.status == .off)
        restart.configure(enabled: true)
        #expect(restart.status == .enabled)
        try FileManager.default.removeItem(at: url)
        restart.refresh()
        #expect(restart.status == .off)
        #expect(LoginItem(service: diskService(), home: sandbox.root, defaults: defaults).status == .off)
    }

    @Test func unrelatedAndSymlinkedAgentsCannotBeChanged() throws {
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let url = sandbox.root.appending(path: currentAgent)
        let service = diskService()
        try service.register()
        var modified = try #require(try readAgent(url))
        modified["KeepAlive"] = true
        let data = try PropertyListSerialization.data(fromPropertyList: modified, format: .xml, options: 0)
        try data.write(to: url)
        let login = LoginItem(service: service, home: sandbox.root, defaults: defaults)
        #expect(login.errorMessage != nil)
        #expect(throws: (any Error).self) { try service.unregister() }
        #expect(throws: (any Error).self) { try service.register() }
        #expect(try Data(contentsOf: url) == data)
        try FileManager.default.removeItem(at: url)
        let target = try sandbox.write(data, at: "other.plist")
        try FileManager.default.createSymbolicLink(at: url, withDestinationURL: target)
        #expect(throws: (any Error).self) { try service.unregister() }
        #expect(throws: (any Error).self) { try service.register() }
        #expect(try Data(contentsOf: target) == data)
        #expect(try FileManager.default.destinationOfSymbolicLink(atPath: url.path) == target.path)
    }

    @Test func migrationRetiresOldRegistrationOnlyOnceAndSurvivesCleanupFailure() throws {
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(true, forKey: "configuredLoginItem")
        var attempts = 0
        let login = LoginItem(service: diskService(), home: sandbox.root, defaults: defaults,
                              previousStatus: { .enabled }, unregisterPrevious: {
            attempts += 1
            #expect(FileManager.default.fileExists(atPath: sandbox.root.appending(path: currentAgent).path))
            throw OjosError("Registration belongs to an older build")
        })
        #expect(login.status == .enabled)
        #expect(login.errorMessage == nil)
        login.configure(enabled: false)
        let restart = LoginItem(service: diskService(), home: sandbox.root, defaults: defaults,
                                previousStatus: { .enabled }, unregisterPrevious: { attempts += 1 })
        #expect(restart.status == .off)
        #expect(attempts == 1)
    }

    @Test(arguments: [LoginStatus.off, .approval, .missingRecord])
    func migrationDoesNotGuessConsentWhenOldServiceIsOffOrUnknown(_ previous: LoginStatus) throws {
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(true, forKey: "configuredLoginItem")
        let login = LoginItem(service: diskService(), home: sandbox.root, defaults: defaults, previousStatus: { previous })
        #expect(login.status == .off)
        login.configure(enabled: true)
        #expect(login.status == .enabled)
    }

    @Test func replacesOnlyTheOldOneShotAgentAndRespectsOptOut() throws {
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let data = try PropertyListSerialization.data(fromPropertyList: [
            "Label": "com.jethrosprojects.ojos",
            "RunAtLoad": true,
            "ProgramArguments": ["/usr/bin/open", "/Example/Ojos.app"]
        ], format: .xml, options: 0)
        let file = try sandbox.write(data, at: agent)
        let login = LoginItem(service: service, home: sandbox.root, defaults: defaults)
        #expect(!FileManager.default.fileExists(atPath: file.path))
        let backups = try FileManager.default.contentsOfDirectory(
            at: sandbox.root.appending(path: ".config/ojos"), includingPropertiesForKeys: nil)
        let backup = try #require(backups.first)
        #expect(try Data(contentsOf: backup) == data)
        #expect(login.status == .enabled)
        login.configure(enabled: false)
        let restart = LoginItem(service: service, home: sandbox.root, defaults: defaults)
        #expect(restart.status == .off)
        #expect(service.attempts == 1)
        restart.configure(enabled: true)
        service.status = .approval
        restart.refresh()
        #expect(restart.status == .approval)
        #expect(service.attempts == 2)
    }

    @Test func returningFromVersionOneRespectsOptOutUntilExplicitlyReenabled() throws {
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let login = LoginItem(service: diskService(), home: sandbox.root, defaults: defaults)
        login.configure(enabled: false)
        let old = try PropertyListSerialization.data(fromPropertyList: [
            "Label": "com.jethrosprojects.ojos", "RunAtLoad": true,
            "ProgramArguments": ["/usr/bin/open", "/Applications/Ojos.app"]
        ], format: .xml, options: 0)
        let file = try sandbox.write(old, at: agent)
        let back = LoginItem(service: diskService(), home: sandbox.root, defaults: defaults)
        #expect(back.status == .off)
        #expect(!FileManager.default.fileExists(atPath: file.path))
        back.configure(enabled: true)
        #expect(back.status == .enabled)
        #expect(FileManager.default.fileExists(atPath: sandbox.root.appending(path: currentAgent).path))
    }

    @Test func invalidAgentRemainsAndBlocksDuplicateRegistration() throws {
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let data = Data("not a plist".utf8)
        let file = try sandbox.write(data, at: agent)
        let login = LoginItem(service: service, home: sandbox.root, defaults: defaults)
        #expect(login.errorMessage != nil)
        #expect(service.attempts == 0)
        #expect(try Data(contentsOf: file) == data)
    }

    @Test func failedRegistrationIsVisibleAndCanBeRetried() throws {
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        service.fail = true
        let login = LoginItem(service: service, home: sandbox.root, defaults: defaults)
        #expect(login.errorMessage == "Denied")
        #expect(login.status == .off)
        service.fail = false
        login.configure(enabled: true)
        #expect(login.status == .enabled)
        #expect(login.errorMessage == nil)
    }

    @Test func missingRecordAllowsFirstRegistrationAndManualRecovery() throws {
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        service.status = .missingRecord
        let login = LoginItem(service: service, home: sandbox.root, defaults: defaults)
        #expect(login.status == .enabled)
        #expect(service.attempts == 1)

        service.status = .missingRecord
        let restart = LoginItem(service: service, home: sandbox.root, defaults: defaults)
        #expect(service.attempts == 1)
        restart.configure(enabled: true)
        #expect(restart.status == .enabled)
        #expect(service.attempts == 2)
    }

    @Test func approvalIsNeverOverridden() throws {
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        service.status = .approval
        let login = LoginItem(service: service, home: sandbox.root, defaults: defaults)
        #expect(login.status == .approval)
        #expect(service.attempts == 0)
    }
}
