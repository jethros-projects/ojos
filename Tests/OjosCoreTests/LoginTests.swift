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
