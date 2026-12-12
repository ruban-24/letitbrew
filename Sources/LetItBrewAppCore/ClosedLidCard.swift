public struct ClosedLidCard: Equatable, Sendable {
    public let title: String
    public let status: String
    public let explanation: String

    public init(closedLidEnabled: Bool, recoveryState: DaemonRecoveryState) {
        let helper = BackgroundHelperPresentationPolicy.resolve(
            closedLidEnabled: closedLidEnabled,
            recoveryState: recoveryState
        )
        guard closedLidEnabled else {
            title = "Closed lid is off"
            status = "Service not in use"
            explanation = "Turn it on below to keep your agents working when you close the lid."
            return
        }
        guard !helper.requiresAttention else {
            title = "Closed lid needs attention"
            status = Self.attentionSummary(recoveryState) ?? helper.detail
            explanation = "Snoozy can keep your Mac awake only while the lid is open."
            return
        }
        title = "Closed lid is on"
        status = helper.showsProgress ? helper.detail : "Service \(helper.status.lowercased())"
        explanation = "Your agents keep working when you close the lid. Your Mac can sleep when they finish."
    }

    private static func attentionSummary(_ state: DaemonRecoveryState) -> String? {
        switch state {
        case .retryableFailure(.automaticRefreshAlreadyAttempted), .retryableFailure(.upgradePreparationFailed):
            "The closed-lid service update stopped."
        default:
            OperationRecoveryCatalog.closedLid(state: state)?.summary
        }
    }
}
