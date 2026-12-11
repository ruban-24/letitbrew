public enum DaemonApprovalContinuity {
    public static func shown(
        previous: DaemonRecoveryState,
        next: DaemonRecoveryState,
        trigger: DaemonRecoveryTrigger
    ) -> DaemonRecoveryState {
        guard case .approvalRequired = previous else { return next }
        switch next {
        case .checking, .restartingSupport:
            return previous
        case .retryableFailure(.explicitSetupRequired),
             .retryableFailure(.handshakeFailed),
             .retryableFailure(.handshakeTimedOut):
            return trigger == .automaticLaunch || trigger == .appActivated
                ? previous
                : next
        default:
            return next
        }
    }
}
