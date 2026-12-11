import AppKit
import LetItBrewAppCore
import LetItBrewCore
import Foundation

extension LetItBrewAppModel: UninstallEnvironment {
    private func failure<Success>(
        _ step: UninstallStep,
        _ message: String,
        _ diagnostic: String
    ) -> Result<Success, UninstallFailure> {
        .failure(UninstallFailure(step: step, message: message, diagnostic: diagnostic))
    }

    func releaseHolds() async -> Result<Void, UninstallFailure> {
        guard await releaseHoldsAwaitingConfirmation() else {
            return failure(
                .releaseHolds,
                "Snoozy could not confirm this Mac's sleep settings were fully restored. Nothing was removed.",
                "system/display power assertion release or closed-lid service lid-hold release did not confirm"
            )
        }
        return .success(())
    }

    func checkDaemon() async -> Result<Void, UninstallFailure> {
        switch await LiveDaemonUninstallPreparer.reconcile(prepare: false) {
        case .answered, .reconciled, .absent:
            return .success(())
        case .failed(let detail):
            return failure(
                .checkDaemon,
                "Snoozy could not safely confirm that its closed-lid service released the Mac's sleep setting. Restart your Mac, reopen Snoozy, and try uninstalling again. Nothing was removed.",
                detail.message
            )
        }
    }

    func reconcileDaemon() async -> Result<UninstallDaemonReconciliation, UninstallFailure> {
        switch await LiveDaemonUninstallPreparer.reconcile() {
        case .reconciled, .answered:
            return .success(.present)
        case .absent:
            return .success(.affirmativelyAbsent)
        case .failed(let detail):
            return failure(
                .reconcileDaemon,
                "Snoozy could not safely confirm that its closed-lid service released the Mac's sleep setting. Restart your Mac, reopen Snoozy, and try uninstalling again. Nothing was removed.",
                detail.message
            )
        }
    }

    func unregisterDaemon() async -> Result<Void, UninstallFailure> {
        switch await LiveDaemonServiceController().stopServiceForRefresh() {
        case .succeeded:
            return .success(())
        case .approvalRequired(let message):
            return failure(.unregisterDaemon, message, "approvalRequired")
        case .ineligible(let message):
            return failure(
                .unregisterDaemon,
                "This copy of Snoozy can't manage its closed-lid service from here. Quit it, then uninstall from a properly signed Snoozy installed directly at /Applications/Snoozy.app — installing it there first if needed.",
                message
            )
        case .failed(let message):
            return failure(
                .unregisterDaemon,
                "Snoozy could not stop its closed-lid service. Nothing was removed.",
                message
            )
        }
    }

    func removeClaudeHooks() async -> Result<Void, UninstallFailure> {
        await removeHooks(
            agentID: "claude",
            agentName: "Claude Code",
            step: .removeClaudeHooks
        )
    }

    func removeCodexHooks() async -> Result<Void, UninstallFailure> {
        await removeHooks(
            agentID: "codex",
            agentName: "Codex",
            step: .removeCodexHooks
        )
    }

    func removeOpenCodeHooks() async -> Result<Void, UninstallFailure> {
        await removeHooks(agentID: "opencode", agentName: "OpenCode", step: .removeOpenCodeHooks)
    }

    func removePiHooks() async -> Result<Void, UninstallFailure> {
        await removeHooks(agentID: "pi", agentName: "Pi", step: .removePiHooks)
    }

    func removeCopilotHooks() async -> Result<Void, UninstallFailure> {
        await removeHooks(agentID: "copilot", agentName: "GitHub Copilot CLI", step: .removeCopilotHooks)
    }

    func removeCursorHooks() async -> Result<Void, UninstallFailure> {
        await removeHooks(agentID: "cursor", agentName: "Cursor", step: .removeCursorHooks)
    }

    func removeGeminiHooks() async -> Result<Void, UninstallFailure> {
        await removeHooks(agentID: "gemini", agentName: "Gemini CLI", step: .removeGeminiHooks)
    }

    func removeQwenHooks() async -> Result<Void, UninstallFailure> {
        await removeHooks(agentID: "qwen", agentName: "Qwen Code", step: .removeQwenHooks)
    }

    func removeKimiHooks() async -> Result<Void, UninstallFailure> {
        await removeHooks(agentID: "kimi", agentName: "Kimi Code", step: .removeKimiHooks)
    }

    private func removeHooks(
        agentID: String,
        agentName: String,
        step: UninstallStep
    ) async -> Result<Void, UninstallFailure> {
        let helperURL = helperURL
        let results = await Task.detached(priority: .userInitiated) {
            AgentHelperBatchRunner.run(
                executableURL: helperURL,
                command: "uninstall",
                agentIDs: [agentID],
                timeout: 5
            )
        }.value
        guard let result = results.first else {
            return failure(
                step,
                "To remove Snoozy's \(agentName) hooks, restore Snoozy from the Trash if needed, open it, turn off the \(agentName) watched-agent switch, then try uninstalling again. Until then, the hooks are inert.",
                "no result"
            )
        }
        guard result.succeeded else {
            return failure(
                step,
                "To remove Snoozy's \(agentName) hooks, restore Snoozy from the Trash if needed, open it, turn off the \(agentName) watched-agent switch, then try uninstalling again. Until then, the hooks are inert.",
                result.timedOut ? "timed out" : "status \(result.status): \(result.output)"
            )
        }
        return .success(())
    }

    func disableLaunchAtLogin() async -> Result<Void, UninstallFailure> {
        let requester = loginItemRequester
        let result = await Task.detached(priority: .userInitiated) {
            requester.request(false)
        }.value
        switch result {
        case .succeeded:
            return .success(())
        case .failed(let launchAtLoginFailure):
            return failure(
                .disableLaunchAtLogin,
                "Open System Settings → General → Login Items & Extensions. Under Open at Login, select Snoozy and click Remove (–). If Snoozy appears under App Background Activity, turn it off.",
                launchAtLoginFailure.diagnostic
            )
        }
    }

    func deleteUserData() async -> Result<Void, UninstallFailure> {
        guard let base = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first else {
            return failure(
                .deleteUserData,
                "Snoozy could not locate its data folder automatically. In Finder, choose Go → Go to Folder…, enter ~/Library/Application Support/Snoozy, then move that folder to the Trash if it exists.",
                "no user Application Support URL; no path was deleted"
            )
        }
        let directory = SessionStorage.applicationSupportDirectory(in: base)
        do {
            try FileManager.default.removeItem(at: directory)
            return .success(())
        } catch let error as NSError
            where error.domain == NSCocoaErrorDomain
            && error.code == NSFileNoSuchFileError {
            return .success(())
        } catch {
            return failure(
                .deleteUserData,
                "In Finder, choose Go → Go to Folder…, enter ~/Library/Application Support/Snoozy, then move that folder to the Trash. It contains no personal data.",
                "\(directory.path): \(error.localizedDescription)"
            )
        }
    }

    func clearPreferences() async -> Result<Void, UninstallFailure> {
        guard let domain = Bundle.main.bundleIdentifier else {
            return failure(.clearPreferences, "Snoozy could not identify its own preferences.", "nil bundleIdentifier")
        }
        await quiesceAutomaticUpdate()
        defaults.removePersistentDomain(forName: domain)
        NtfyTokenKeychain().delete()
        guard defaults.synchronize() else {
            return failure(
                .clearPreferences,
                "Open Terminal and run: defaults delete \(domain)",
                "UserDefaults.synchronize() returned false for domain \(domain)"
            )
        }
        return .success(())
    }

    func trashBundle() async -> Result<Void, UninstallFailure> {
        let bundleURL = Bundle.main.bundleURL
        do {
            let moved = try await NSWorkspace.shared.recycle([bundleURL])
            guard moved[bundleURL] != nil else {
                return failure(
                    .trashBundle,
                    "In Finder, open Applications and move \(bundleURL.lastPathComponent) to the Trash.",
                    "\(bundleURL.path): not present in the recycle result"
                )
            }
            return .success(())
        } catch {
            return failure(
                .trashBundle,
                "In Finder, open Applications and move \(bundleURL.lastPathComponent) to the Trash.",
                "\(bundleURL.path): \(error.localizedDescription)"
            )
        }
    }
}
