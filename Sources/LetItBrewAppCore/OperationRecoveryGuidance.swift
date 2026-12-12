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
        diagnostic: String?,
        wording: LoginItemsWording = .current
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
                    "Open Settings → Agents and disconnect each affected agent.",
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
                    wording.openPane,
                    "Remove Snoozy from Open at Login. \(wording.turnOffStep)",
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

    public static func closedLid(
        state: DaemonRecoveryState,
        wording: LoginItemsWording = .current
    ) -> RecoveryGuidance? {
        switch state {
        case .checking, .finishingUpdate, .restartingSupport, .ready, .deferredUntilEnabled:
            nil
        case .approvalRequired(let message):
            guidance(
                id: "closed-lid-approval",
                title: "macOS is waiting for your OK",
                summary: "macOS needs your OK before the service can run",
                steps: [
                    "Click Open Background Items…",
                    "\(wording.turnOnStep) \(wording.authenticationHint)",
                    "Come back to Snoozy. It checks again by itself.",
                ],
                actions: [.openLoginItems],
                diagnostic: message
            )
        case .ineligible(let message):
            guidance(
                id: "closed-lid-ineligible",
                title: "This copy of Snoozy can't run the service",
                summary: "This copy of Snoozy can't run the closed-lid service",
                steps: [
                    "Quit Snoozy.",
                    "Make sure Snoozy.app is in your Applications folder.",
                    "Open Snoozy from Applications and turn closed lid on again.",
                ],
                actions: [.revealApplication],
                diagnostic: message
            )
        case .retryableFailure(let failure):
            closedLid(failure: failure, wording: wording)
        }
    }

    private static func closedLid(
        failure: DaemonRecoveryFailure,
        wording: LoginItemsWording
    ) -> RecoveryGuidance {
        let repair = "Click Repair. Snoozy restarts the closed-lid service."
        let restart = "If it still needs attention, restart your Mac and open Snoozy again."
        let lidOpen = "Until then, Snoozy keeps the Mac awake only while the lid is open."
        let (id, title, summary, steps): (String, String, String, [String]) = switch failure {
        case .explicitSetupRequired:
            (
                "closed-lid-setup",
                "Closed lid isn't set up yet",
                "The service isn't set up on this Mac yet",
                [
                    "Click Repair to set up the closed-lid service.",
                    "\(wording.openPaneIfAsked) \(wording.turnOnStep)",
                    lidOpen,
                ]
            )
        case .incompatibleProtocol, .unexpectedDaemonBuild:
            (
                "closed-lid-update",
                "The closed-lid service is out of date",
                "The service is updating and can't hold the Mac awake",
                [
                    "Snoozy was updated, but the closed-lid service is still the previous version.",
                    "Click Repair. Snoozy restarts the service with this version.",
                    restart,
                ]
            )
        case .automaticRefreshAlreadyAttempted, .upgradePreparationFailed:
            (
                "closed-lid-update-stalled",
                "The service update didn't finish",
                "The service update didn't finish, so it can't hold the Mac awake",
                [
                    "Snoozy tried to update the closed-lid service by itself and stopped partway.",
                    repair,
                    restart,
                ]
            )
        case .handshakeFailed, .handshakeTimedOut:
            (
                "closed-lid-unreachable",
                "Snoozy can't reach the service",
                "Snoozy can't reach the service, so it can't hold the Mac awake",
                [repair, restart, lidOpen]
            )
        case .reconciliationBlocked:
            (
                "closed-lid-reconcile",
                "The service is stuck",
                "The service couldn't restore your Mac's usual sleep setting",
                [repair, restart, lidOpen]
            )
        case .serviceStopFailed:
            (
                "closed-lid-stop",
                "The old service didn't stop",
                "The old service didn't stop, so the new one can't start",
                [repair, restart]
            )
        case .serviceStartFailed:
            (
                "closed-lid-start",
                "The service didn't start",
                "The service didn't start, so it can't hold the Mac awake",
                [
                    repair,
                    "\(wording.openPaneIfAsked) \(wording.turnOnStep)",
                    restart,
                ]
            )
        case .persistenceFailed:
            (
                "closed-lid-persistence",
                "Snoozy couldn't save the service's state",
                "Snoozy couldn't save the service's state, so it can't hold the Mac awake",
                [
                    "Check that your startup disk has free space.",
                    repair,
                    restart,
                ]
            )
        }
        return guidance(
            id: id,
            title: title,
            summary: summary,
            steps: steps,
            actions: [],
            diagnostic: failure.diagnosticMessage
        )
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
                "In Settings → Agents, disconnect \(agent).",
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
