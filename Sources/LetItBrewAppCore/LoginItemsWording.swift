import Foundation

public struct LoginItemsWording: Equatable, Sendable {
    public let pane: String
    public let section: String?

    public static let current = resolve(macOS: runningSystem)

    public static func resolve(macOS version: OperatingSystemVersion) -> LoginItemsWording {
        let loginItems = String(localized: "Login Items")
        let loginItemsAndExtensions = String(localized: "Login Items & Extensions")
        let allowInTheBackground = String(localized: "Allow in the Background")
        return switch (version.majorVersion, version.minorVersion) {
        case (14, _):
            .init(pane: loginItems, section: allowInTheBackground)
        case (15, _):
            .init(pane: loginItemsAndExtensions, section: allowInTheBackground)
        case (27, 2):
            .init(pane: loginItemsAndExtensions, section: String(localized: "App Background Activity"))
        case (26, _), (27, _):
            .init(pane: loginItemsAndExtensions, section: nil)
        default:
            .init(pane: loginItems, section: nil)
        }
    }

    public var openPath: String {
        String(localized: "Open System Settings → General → \(pane).")
    }

    public var openPane: String {
        String(localized: "Open \(pane) in System Settings.")
    }

    public var openPaneIfAsked: String {
        String(localized: "If macOS asks, open \(pane).")
    }

    public var openedPane: String {
        String(localized: "We opened General → \(pane) for you.")
    }

    public var openingHint: String {
        String(localized: "Opens System Settings → General → \(pane).")
    }

    public var openAtLoginHint: String {
        openingHint + " " + String(localized: "Look for Snoozy under Open at Login.")
    }

    public var turnOnStep: String {
        if let section {
            String(localized: "Under \(section), turn on Snoozy.")
        } else {
            String(localized: "Find Snoozy in the background activity list and turn it on.")
        }
    }

    public var turnOffStep: String {
        if let section {
            String(localized: "If Snoozy appears under \(section), turn it off.")
        } else {
            String(localized: "If Snoozy appears in the background activity list, turn it off.")
        }
    }

    public var authenticationHint: String {
        String(localized: "If macOS asks, use Touch ID or enter your password.")
    }

    public var directions: String {
        openPath + " " + turnOnStep
    }

    public var spokenGuide: String {
        guard let section else { return turnOnStep }
        return String(localized: "In \(pane), under \(section), turn on the switch next to Snoozy.")
    }

    public var approvalInstructions: String {
        [
            directions,
            String(localized: "macOS may ask for an administrator password or Touch ID."),
            String(localized: "Return to Snoozy when you’re done; it will check automatically."),
        ].joined(separator: " ")
    }

    public var removalInstructions: String {
        [
            openPath,
            String(localized: "Under Open at Login, select Snoozy and click Remove (–)."),
            turnOffStep,
        ].joined(separator: " ")
    }

    private static var runningSystem: OperatingSystemVersion {
#if DEBUG
        if let preview = ProcessInfo.processInfo.environment["LETITBREW_DESIGN_PREVIEW_MACOS"] {
            let parts = preview.split(separator: ".").compactMap { Int($0) }
            return OperatingSystemVersion(
                majorVersion: parts.first ?? 0,
                minorVersion: parts.dropFirst().first ?? 0,
                patchVersion: 0
            )
        }
#endif
        return ProcessInfo.processInfo.operatingSystemVersion
    }
}
