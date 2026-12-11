import Foundation
import Testing
@testable import LetItBrewAppCore

private let approval = "Turn on Snoozy in Login Items."

@Test(arguments: [
    DaemonHandshakeResult.failed(message: "XPC connection invalid"),
    .timedOut,
])
func silentServiceAwaitingApprovalReportsApproval(_ handshake: DaemonHandshakeResult) {
    #expect(DaemonServiceApproval.handshake(
        handshake,
        serviceStatus: .requiresApproval,
        approvalMessage: approval
    ) == .approvalRequired(message: approval))
}

@Test(arguments: [
    DaemonServiceRegistrationStatus.notRegistered,
    .enabled,
    .notFound,
])
func silentServiceNotAwaitingApprovalKeepsTheFailure(_ status: DaemonServiceRegistrationStatus) {
    let failed = DaemonHandshakeResult.failed(message: "XPC connection invalid")
    #expect(DaemonServiceApproval.handshake(
        failed,
        serviceStatus: status,
        approvalMessage: approval
    ) == failed)
}

@Test func respondingServiceIsNeverReportedAsAwaitingApproval() {
    let responded = DaemonHandshakeResult.responded(DaemonHandshakeEvidence(
        protocolVersion: 1,
        daemonBuild: "daemon",
        reconciliation: .healthy
    ))
    #expect(DaemonServiceApproval.handshake(
        responded,
        serviceStatus: .requiresApproval,
        approvalMessage: approval
    ) == responded)
}

private struct SilentHandshake: DaemonHandshakeChecking {
    let result: DaemonHandshakeResult
    func checkHandshake() async -> DaemonHandshakeResult { result }
    func prepareForRefresh() async -> DaemonRecoveryPreparationResult {
        .failed(message: "unused")
    }
}

private struct RefusingService: DaemonServiceControlling {
    func stopServiceForRefresh() async -> DaemonServiceOperationResult {
        .failed(message: "must not stop")
    }
    func startService() async -> DaemonServiceOperationResult {
        .failed(message: "must not register")
    }
}

private struct NeverHealthy: DaemonRecoveryPersisting {
    func loadRecoverySnapshot() -> DaemonRecoveryPersistenceLoadResult {
        .loaded(DaemonRecoveryPersistenceSnapshot(
            lastHealthyIdentity: nil,
            automaticRefreshAttemptIdentity: nil
        ))
    }
    func recordAutomaticRefreshAttempt(
        _ identity: DaemonRecoveryIdentity
    ) -> DaemonRecoveryPersistenceWriteResult { .succeeded }
    func recordHealthyIdentity(
        _ identity: DaemonRecoveryIdentity
    ) -> DaemonRecoveryPersistenceWriteResult { .succeeded }
}

// UAT bug: after Turn On, the Welcome step's background re-check runs as an
// automatic launch. On a Mac where the service was never healthy, that used
// to end in "Not set up" while macOS was still waiting for approval.
@Test func automaticRecheckWhileAwaitingApprovalStaysWaitingForApproval() async {
    let handshake = DaemonServiceApproval.handshake(
        .failed(message: "XPC connection invalid"),
        serviceStatus: .requiresApproval,
        approvalMessage: approval
    )
    let recovery = DaemonRecoveryCoordinator(
        handshakeChecker: SilentHandshake(result: handshake),
        serviceController: RefusingService(),
        persistence: NeverHealthy()
    )

    let state = await recovery.run(
        context: DaemonRecoveryContext(
            expectedIdentity: DaemonRecoveryIdentity(
                protocolVersion: 1,
                appBuild: "app",
                daemonBuild: "daemon"
            ),
            closedLidEnabled: true,
            mayManageService: true
        ),
        trigger: .automaticLaunch
    )

    #expect(state == .approvalRequired(message: approval))
    #expect(WelcomeClosedLidStatus.resolve(
        closedLidEnabled: true,
        recoveryState: state
    ).state == .waitingForApproval)
    #expect(ClosedLidSetupAttentionPolicy.needsAttention(
        closedLidEnabled: true,
        recoveryState: state,
        reconnectPending: false
    ))
}
