public enum DaemonApprovalContinuity {
    public static func shown(
        previous: DaemonRecoveryState,
        next: DaemonRecoveryState,
        trigger: DaemonRecoveryTrigger
    ) -> DaemonRecoveryState {
        if trigger == .recheck, isSettled(previous), isQuiet(next) {
            return previous
        }
        guard case .approvalRequired = previous else { return next }
        switch next {
        case .checking, .restartingSupport:
            return previous
        case .retryableFailure(.explicitSetupRequired),
             .retryableFailure(.handshakeFailed),
             .retryableFailure(.handshakeTimedOut):
            return trigger == .userRequestedRetry || trigger == .userRequestedSetup
                ? next
                : previous
        default:
            return next
        }
    }

    public static func awaitsRecheck(_ state: DaemonRecoveryState) -> Bool {
        switch state {
        case .approvalRequired,
             .retryableFailure(.handshakeFailed),
             .retryableFailure(.handshakeTimedOut):
            true
        default:
            false
        }
    }

    private static func isSettled(_ state: DaemonRecoveryState) -> Bool {
        switch state {
        case .checking, .restartingSupport, .finishingUpdate: false
        default: true
        }
    }

    private static func isQuiet(_ state: DaemonRecoveryState) -> Bool {
        switch state {
        case .checking,
             .restartingSupport,
             .retryableFailure(.explicitSetupRequired),
             .retryableFailure(.handshakeFailed),
             .retryableFailure(.handshakeTimedOut):
            true
        default:
            false
        }
    }
}
