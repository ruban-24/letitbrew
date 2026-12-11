/// The closed-lid service's registration status, as `SMAppService.status`
/// reports it.
public enum DaemonServiceRegistrationStatus: Equatable, Sendable {
    case notRegistered
    case enabled
    case requiresApproval
    case notFound
}

public enum DaemonServiceApproval {
    /// A service that macOS registered but the user has not yet allowed never
    /// starts, so its handshake only fails. Report that as awaiting approval,
    /// so every recovery trigger keeps showing approval until the user
    /// allows it.
    public static func handshake(
        _ handshake: DaemonHandshakeResult,
        serviceStatus: DaemonServiceRegistrationStatus,
        approvalMessage: String
    ) -> DaemonHandshakeResult {
        switch handshake {
        case .failed, .timedOut:
            serviceStatus == .requiresApproval
                ? .approvalRequired(message: approvalMessage)
                : handshake
        case .responded, .approvalRequired:
            handshake
        }
    }
}
