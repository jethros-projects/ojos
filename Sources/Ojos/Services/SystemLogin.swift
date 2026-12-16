import Foundation
import OjosCore
import ServiceManagement

struct SystemLogin: LoginService {
    private let item = SMAppService.mainApp

    var status: LoginStatus {
        guard Bundle.main.bundleURL.pathExtension == "app" else { return .unavailable }
        return switch item.status {
        case .notRegistered: .off
        case .enabled: .enabled
        case .requiresApproval: .approval
        case .notFound: .missingRecord
        @unknown default: .unavailable
        }
    }

    func register() throws { try item.register() }
    func unregister() throws { try item.unregister() }
    func openSettings() { SMAppService.openSystemSettingsLoginItems() }
}
