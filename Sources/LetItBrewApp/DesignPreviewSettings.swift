#if DEBUG
import LetItBrewAppCore
import LetItBrewCore
import SwiftUI

enum DesignPreviewSettingsState: String {
    case lidAttention
    case lidOff
    case phone
    case uninstall

    static var requested: DesignPreviewSettingsState? {
        ProcessInfo.processInfo.environment["LETITBREW_DESIGN_PREVIEW_SETTINGS"].flatMap(Self.init(rawValue:))
    }
}

extension LetItBrewAppModel {
    @MainActor
    static func designPreview(settings state: DesignPreviewSettingsState?) -> LetItBrewAppModel {
        let model = designPreview(menu: DesignPreviewMenuState.requested ?? .working)
        model.setDesktopAlerts(true)
        switch state {
        case .lidAttention, .lidOff:
            model.configureDesignPreview(
                awakeSince: model.awakeSince,
                lastStretch: model.lastStretch,
                closedLidEnabled: state == .lidAttention,
                closedLidState: state == .lidAttention
                    ? .retryableFailure(.automaticRefreshAlreadyAttempted(message: "The service update stopped partway."))
                    : .deferredUntilEnabled,
                connectedAgents: [.claude, .codex]
            )
        case .phone:
            model.phoneAlerts.setUp()
        case .uninstall:
            model.showDesignPreviewUninstallConfirmation()
        case nil:
            break
        }
        return model
    }
}
#endif
