public struct WelcomeClosedLidStatus: Equatable, Sendable {
    public enum State: Equatable, Sendable {
        case notSetUp
        case checking
        case waitingForApproval
        case allowed
        case problem
    }

    public enum Action: Equatable, Sendable {
        case turnOn
        case openSystemSettings
        case tryAgain
    }

    public let state: State
    public let label: String
    public let detail: String
    public let action: Action?

    public static func resolve(
        closedLidEnabled: Bool,
        recoveryState: DaemonRecoveryState,
        wording: LoginItemsWording = .current
    ) -> WelcomeClosedLidStatus {
        guard closedLidEnabled else { return notSetUp }
        switch recoveryState {
        case .deferredUntilEnabled, .retryableFailure(.explicitSetupRequired):
            return notSetUp
        case .checking, .finishingUpdate, .restartingSupport:
            return .init(
                state: .checking,
                label: "Checking",
                detail: "Snoozy is checking the closed-lid service.",
                action: nil
            )
        case .approvalRequired:
            return .init(
                state: .waitingForApproval,
                label: "Waiting for your approval",
                detail: wording.directions,
                action: .openSystemSettings
            )
        case .ready:
            return .init(
                state: .allowed,
                label: "Allowed",
                detail: "You’re all set.",
                action: nil
            )
        case .retryableFailure:
            return .init(
                state: .problem,
                label: "Couldn’t start",
                detail: "The closed-lid service didn’t start. Try again, or set it up later in Settings → Closed Lid.",
                action: .tryAgain
            )
        case .ineligible:
            return .init(
                state: .problem,
                label: "Not available",
                detail: "The closed-lid service works only when Snoozy runs from Applications.",
                action: nil
            )
        }
    }

    public var lead: String {
        let promise = "Your agents can keep working when you close your MacBook."
        return switch state {
        case .notSetUp, .waitingForApproval: promise + "\nSnoozy will open Login Items so you can allow it."
        case .checking, .allowed: promise + "\n" + detail
        case .problem: promise
        }
    }

    public var primaryTitle: String {
        switch action {
        case .turnOn: "Turn On Closed Lid"
        case .openSystemSettings: "Open Login Items"
        case .tryAgain: "Try Again"
        case nil: state == .checking ? "Checking…" : "Continue"
        }
    }

    public func showsLoginItemsGuide(afterWaiting: Bool) -> Bool {
        state == .waitingForApproval || (afterWaiting && state == .allowed)
    }

    private static let notSetUp = WelcomeClosedLidStatus(
        state: .notSetUp,
        label: "Not set up",
        detail: "Turn it on, then allow Snoozy when macOS asks.",
        action: .turnOn
    )
}
