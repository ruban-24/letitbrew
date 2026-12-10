import ServiceManagement
import LetItBrewAppCore

struct LoginItemRegistration: LaunchAtLoginRegistering {
    func setEnabled(_ enabled: Bool) throws {
        let service = SMAppService.mainApp
        if enabled {
            try service.register()
        } else {
            try service.unregister()
        }
    }

    @MainActor
    func openSystemSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}
