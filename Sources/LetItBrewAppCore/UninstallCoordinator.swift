import Foundation

public enum UninstallStep: String, CaseIterable, Equatable, Sendable {
    case releaseHolds
    case checkDaemon
    case reconcileDaemon
    case unregisterDaemon
    case removeClaudeHooks
    case removeCodexHooks
    case removeOpenCodeHooks
    case removeCopilotHooks
    case removePiHooks
    case removeCursorHooks
    case removeGeminiHooks
    case removeQwenHooks
    case removeKimiHooks
    case retainBundleForHookRetry
    case disableLaunchAtLogin
    case deleteUserData
    case clearPreferences
    case trashBundle

    public var isGate: Bool {
        switch self {
        case .releaseHolds, .checkDaemon, .reconcileDaemon, .unregisterDaemon:
            true
        case .removeClaudeHooks, .removeCodexHooks,
             .removeOpenCodeHooks, .removeCopilotHooks, .removePiHooks,
             .removeCursorHooks, .removeGeminiHooks, .removeQwenHooks, .removeKimiHooks,
             .retainBundleForHookRetry,
             .disableLaunchAtLogin,
             .deleteUserData, .clearPreferences, .trashBundle:
            false
        }
    }

    public var retainsBundleWhenReported: Bool {
        self == .retainBundleForHookRetry || self == .trashBundle
    }
}

public struct UninstallFailure: Error, Equatable, Sendable {
    public let step: UninstallStep
    public let message: String
    public let diagnostic: String

    public init(step: UninstallStep, message: String, diagnostic: String) {
        self.step = step
        self.message = message
        self.diagnostic = diagnostic
    }
}

public enum UninstallState: Equatable, Sendable {
    case idle
    case awaitingConfirmation
    case blocked(UninstallFailure, offersDiagnostic: Bool)
    case report(leftovers: [UninstallFailure])
    case finished
}

public enum UninstallDaemonReconciliation: Equatable, Sendable {
    case present
    case affirmativelyAbsent
}

public protocol UninstallEnvironment: AnyObject, Sendable {
    func releaseHolds() async -> Result<Void, UninstallFailure>
    func checkDaemon() async -> Result<Void, UninstallFailure>
    func reconcileDaemon() async -> Result<UninstallDaemonReconciliation, UninstallFailure>
    func unregisterDaemon() async -> Result<Void, UninstallFailure>
    func removeClaudeHooks() async -> Result<Void, UninstallFailure>
    func removeCodexHooks() async -> Result<Void, UninstallFailure>
    func removeOpenCodeHooks() async -> Result<Void, UninstallFailure>
    func removeCopilotHooks() async -> Result<Void, UninstallFailure>
    func removePiHooks() async -> Result<Void, UninstallFailure>
    func removeCursorHooks() async -> Result<Void, UninstallFailure>
    func removeGeminiHooks() async -> Result<Void, UninstallFailure>
    func removeQwenHooks() async -> Result<Void, UninstallFailure>
    func removeKimiHooks() async -> Result<Void, UninstallFailure>
    func disableLaunchAtLogin() async -> Result<Void, UninstallFailure>
    func deleteUserData() async -> Result<Void, UninstallFailure>
    func clearPreferences() async -> Result<Void, UninstallFailure>
    func trashBundle() async -> Result<Void, UninstallFailure>
}

@MainActor
public final class UninstallCoordinator {
    public static let automaticGateAttempts = 2

    public private(set) var state: UninstallState = .idle

    private let environment: any UninstallEnvironment
    private var userRetryCount = 0
    private var isTearingDown = false

    public init(environment: any UninstallEnvironment) {
        self.environment = environment
    }

    public func beginPrecheck() async {
        guard state == .idle else { return }
        await runPrecheck()
    }

    public func retryPrecheck() async {
        guard case .blocked = state else { return }
        userRetryCount += 1
        await runPrecheck()
    }

    public func cancel() {
        guard !isTearingDown else { return }
        state = .idle
    }

    public func confirm() async {
        guard state == .awaitingConfirmation else { return }
        isTearingDown = true
        defer { isTearingDown = false }

        if case .failure(let failure) = await environment.releaseHolds() {
            state = .blocked(failure, offersDiagnostic: true)
            return
        }
        let reconciliation: UninstallDaemonReconciliation
        switch await environment.reconcileDaemon() {
        case .success(let result):
            reconciliation = result
        case .failure(let failure):
            state = .blocked(failure, offersDiagnostic: true)
            return
        }
        if reconciliation == .present,
           case .failure(let failure) = await environment.unregisterDaemon() {
            state = .blocked(failure, offersDiagnostic: true)
            return
        }

        let hookRemovals: [() async -> Result<Void, UninstallFailure>] = [
            environment.removeClaudeHooks,
            environment.removeCodexHooks,
            environment.removeOpenCodeHooks,
            environment.removeCopilotHooks,
            environment.removePiHooks,
            environment.removeCursorHooks,
            environment.removeGeminiHooks,
            environment.removeQwenHooks,
            environment.removeKimiHooks,
        ]

        var leftovers: [UninstallFailure] = []
        for operation in hookRemovals {
            if case .failure(let failure) = await operation() {
                leftovers.append(failure)
            }
        }
        if !leftovers.isEmpty {
            leftovers.append(UninstallFailure(
                step: .retainBundleForHookRetry,
                message: "Snoozy was kept installed so hook removal can be retried.",
                diagnostic: "Application bundle retained because one or more agent hooks could not be removed."
            ))
            state = .report(leftovers: leftovers)
            return
        }

        let bestEffort: [() async -> Result<Void, UninstallFailure>] = [
            environment.disableLaunchAtLogin,
            environment.deleteUserData,
            environment.clearPreferences,
            environment.trashBundle,
        ]

        for operation in bestEffort {
            if case .failure(let failure) = await operation() {
                leftovers.append(failure)
            }
        }

        state = leftovers.isEmpty ? .finished : .report(leftovers: leftovers)
    }

    public func acknowledgeReport() {
        guard case .report = state else { return }
        state = .finished
    }

    private func runPrecheck() async {
        for attempt in 1...Self.automaticGateAttempts {
            if let failure = await firstPrecheckFailure() {
                guard attempt == Self.automaticGateAttempts else { continue }
                state = .blocked(failure, offersDiagnostic: userRetryCount > 0)
                return
            }
            state = .awaitingConfirmation
            return
        }
    }

    private func firstPrecheckFailure() async -> UninstallFailure? {
        if case .failure(let failure) = await environment.releaseHolds() {
            return failure
        }
        if case .failure(let failure) = await environment.checkDaemon() {
            return failure
        }
        return nil
    }
}
