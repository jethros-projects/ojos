import Foundation
import OjosCore
import ServiceManagement

extension LoginItem {
    static func system(home: URL) -> LoginItem {
        let service = LoginAgent(home: home, app: Bundle.main.bundleURL) {
            SMAppService.openSystemSettingsLoginItems()
        }
        return LoginItem(service: service, home: home, defaults: .standard, previousStatus: {
            switch SMAppService.mainApp.status {
            case .notRegistered: .off
            case .enabled: .enabled
            case .requiresApproval: .approval
            case .notFound: .missingRecord
            @unknown default: .unavailable
            }
        }, unregisterPrevious: { try SMAppService.mainApp.unregister() })
    }
}
