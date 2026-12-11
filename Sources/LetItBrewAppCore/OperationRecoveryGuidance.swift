import Foundation

public struct RecoveryStep: Equatable, Sendable {
    public let text: String
}

public enum RecoveryAction: Equatable, Sendable {
    case openURL(URL)
    case copyDetails(String)
    case openLoginItems
    case revealApplication
}

public struct RecoveryGuidance: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let summary: String
    public let steps: [RecoveryStep]
    public let actions: [RecoveryAction]
}

public enum OperationRecoveryCatalog {
    public static func update(
        kind: OneClickUpdateFailure.Kind,
        diagnostic: String?
    ) -> RecoveryGuidance {
        switch kind {
        case .discovery:
            guidance(
                id: "update-discovery",
                title: "Could not check for updates",
                summary: "Snoozy did not change the installed app.",
                steps: [
                    "Check your internet connection.",
                    "Open Releases and download the signed versioned DMG.",
                    "Quit Snoozy before replacing the app in Applications.",
                    "Your Snoozy settings stay in place.",
                ],
                actions: [.openURL(ProductLinks.releases)],
                diagnostic: diagnostic
            )
        case .download:
            guidance(
                id: "update-download",
                title: "Could not download the update",
                summary: "Snoozy did not change the installed app.",
                steps: [
                    "Check your internet connection.",
                    "Open Releases and download the signed versioned DMG.",
                    "Quit Snoozy before replacing the app in Applications.",
                    "Your Snoozy settings stay in place.",
                ],
                actions: [.openURL(ProductLinks.releases)],
                diagnostic: diagnostic
            )
        case .verification:
            guidance(
                id: "update-verification",
                title: "Could not verify the update",
                summary: "Snoozy stopped before replacing the installed app.",
                steps: [
                    "Remove only the failed download.",
                    "Open Releases and download a fresh signed versioned DMG.",
                    "Keep Gatekeeper enabled and reopen the DMG normally.",
                    "Quit Snoozy before replacing the app in Applications. Your settings stay in place.",
                ],
                actions: [.openURL(ProductLinks.releases)],
                diagnostic: diagnostic
            )
        case .replacement:
            guidance(
                id: "update-replacement",
                title: "Could not replace Snoozy",
                summary: "The installed app may still be the previous version.",
                steps: [
                    "Open Releases and download the signed versioned DMG.",
                    "Quit Snoozy before replacing the app in Applications.",
                    "Replace only Snoozy.app, then reopen it normally.",
                    "Your Snoozy settings stay in place.",
                ],
                actions: [.openURL(ProductLinks.releases), .revealApplication],
                diagnostic: diagnostic
            )
        case .relaunch:
            guidance(
                id: "update-relaunch",
                title: "Finish the update manually",
                summary: "Snoozy could not confirm that the updated app reopened.",
                steps: [
                    "Open Releases and download the signed versioned DMG.",
                    "Quit Snoozy before replacing the app in Applications.",
                    "Replace only Snoozy.app, then reopen it normally.",
                    "Your Snoozy settings stay in place.",
                ],
                actions: [.openURL(ProductLinks.releases), .revealApplication],
                diagnostic: diagnostic
            )
        }
    }

    public static func uninstall(
        step: UninstallStep,
        failureInstruction: String? = nil,
        diagnostic: String?
    ) -> RecoveryGuidance {
        switch step {
        case .releaseHolds:
            guidance(
                id: "uninstall-release-holds",
                title: "Snoozy is still releasing sleep holds",
                summary: "Nothing was removed.",
                steps: [
                    "Keep Snoozy in Applications.",
                    "Quit and reopen Snoozy, then try uninstalling again.",
                    "Do not move the app to the Trash until uninstall confirms the sleep holds are released.",
                ],
                actions: [],
                diagnostic: diagnostic
            )
        case .checkDaemon, .reconcileDaemon:
            guidance(
                id: "uninstall-reconcile-daemon",
                title: "Could not check the closed-lid service",
                summary: "Nothing was removed.",
                steps: [
                    "Keep Snoozy in Applications.",
                    "Restart your Mac, reopen Snoozy, then try uninstalling again.",
                    "Do not move the app to the Trash until uninstall confirms the closed-lid service is reconciled.",
                ],
                actions: [],
                diagnostic: diagnostic
            )
        case .unregisterDaemon:
            guidance(
                id: "uninstall-unregister-daemon",
                title: "Could not unregister the closed-lid service",
                summary: "Nothing was removed.",
                steps: [
                    "Keep Snoozy installed in Applications.",
                    "Open Snoozy from Applications and try uninstalling again.",
                    "Do not move the app to the Trash until uninstall confirms the closed-lid service is unregistered.",
                ],
                actions: [.revealApplication],
                diagnostic: diagnostic
            )
        case .removeClaudeHooks:
            hookGuidance(agent: "Claude Code", id: "claude", diagnostic: diagnostic)
        case .removeCodexHooks:
            hookGuidance(agent: "Codex", id: "codex", diagnostic: diagnostic)
        case .removeOpenCodeHooks:
            hookGuidance(agent: "OpenCode", id: "opencode", diagnostic: diagnostic)
        case .removePiHooks:
            hookGuidance(agent: "Pi", id: "pi", diagnostic: diagnostic)
        case .removeCopilotHooks:
            hookGuidance(agent: "GitHub Copilot CLI", id: "copilot", diagnostic: diagnostic)
        case .removeCursorHooks:
            hookGuidance(agent: "Cursor", id: "cursor", diagnostic: diagnostic)
        case .removeGeminiHooks:
            hookGuidance(agent: "Gemini CLI", id: "gemini", diagnostic: diagnostic)
        case .removeQwenHooks:
            hookGuidance(agent: "Qwen Code", id: "qwen", diagnostic: diagnostic)
        case .removeKimiHooks:
            hookGuidance(agent: "Kimi Code", id: "kimi", diagnostic: diagnostic)
        case .retainBundleForHookRetry:
            guidance(
                id: "uninstall-retained-app",
                title: "Keep Snoozy installed for now",
                summary: "Snoozy and one or more agent hooks may remain.",
                steps: [
                    "Keep Snoozy installed in Applications.",
                    "Open Snoozy and turn off each affected watched-agent switch.",
                    "Try uninstalling again.",
                ],
                actions: [],
                diagnostic: diagnostic
            )
        case .disableLaunchAtLogin:
            guidance(
                id: "uninstall-login-item",
                title: "Could not turn off Launch at Login",
                summary: "The Snoozy login item may still be enabled.",
                steps: [
                    "Open Login Items & Extensions in System Settings.",
                    "Remove Snoozy from Open at Login and turn off its App Background Activity entry if it appears.",
                ],
                actions: [.openLoginItems],
                diagnostic: diagnostic
            )
        case .deleteUserData:
            guidance(
                id: "uninstall-user-data",
                title: "Could not remove Snoozy data",
                summary: "Snoozy's user data may remain.",
                steps: [
                    "In Finder, choose Go → Go to Folder…",
                    "Enter ~/Library/Application Support/Snoozy.",
                    "Move only that Snoozy folder to the Trash.",
                ],
                actions: [],
                diagnostic: diagnostic
            )
        case .clearPreferences:
            guidance(
                id: "uninstall-preferences",
                title: "Could not remove Snoozy preferences",
                summary: "Snoozy preferences may remain.",
                steps: [
                    "Quit Snoozy.",
                    failureInstruction
                        ?? "Reopen this copy of Snoozy and try uninstalling again.",
                ],
                actions: [],
                diagnostic: diagnostic
            )
        case .trashBundle:
            guidance(
                id: "uninstall-app",
                title: "Could not move Snoozy to the Trash",
                summary: "The closed-lid service was already handled.",
                steps: [
                    "Open Applications in Finder.",
                    "Move only Snoozy.app to the Trash.",
                ],
                actions: [.revealApplication],
                diagnostic: diagnostic
            )
        }
    }

    private static func hookGuidance(
        agent: String,
        id: String,
        diagnostic: String?
    ) -> RecoveryGuidance {
        guidance(
            id: "uninstall-\(id)-hooks",
            title: "Could not remove the \(agent) hook",
            summary: "The Snoozy-owned \(agent) hook may remain.",
            steps: [
                "Restore Snoozy from the Trash if needed, then open it.",
                "Turn off the \(agent) watched-agent switch.",
                "Try uninstalling again. Snoozy leaves foreign hooks and project settings alone.",
            ],
            actions: [],
            diagnostic: diagnostic
        )
    }

    private static func guidance(
        id: String,
        title: String,
        summary: String,
        steps: [String],
        actions: [RecoveryAction],
        diagnostic: String?
    ) -> RecoveryGuidance {
        RecoveryGuidance(
            id: id,
            title: title,
            summary: summary,
            steps: steps.map(RecoveryStep.init(text:)),
            actions: actions + (diagnostic.map { [.copyDetails($0)] } ?? [])
        )
    }
}
