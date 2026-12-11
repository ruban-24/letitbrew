import Testing
@testable import LetItBrewAppCore

@Test func aServiceLeftOnTheOldBuildExplainsItselfInPlainWords() {
    let failure = DaemonRecoveryFailure.unexpectedDaemonBuild(expected: "46", received: "45")
    let guidance = OperationRecoveryCatalog.closedLid(state: .retryableFailure(failure))
    #expect(guidance?.summary == "The service is updating and can't hold the Mac awake")
    #expect(guidance?.steps.isEmpty == false)
    #expect(guidance?.actions.contains(.copyDetails(failure.diagnosticMessage)) == true)
}

private let everyFailure: [DaemonRecoveryFailure] = [
    .explicitSetupRequired(message: "raw setup"),
    .automaticRefreshAlreadyAttempted(message: "raw refresh"),
    .handshakeFailed(message: "raw handshake"),
    .handshakeTimedOut,
    .incompatibleProtocol(expected: 4, received: 3),
    .unexpectedDaemonBuild(expected: "46", received: "45"),
    .reconciliationBlocked(message: "raw reconcile"),
    .upgradePreparationFailed(message: "raw upgrade"),
    .serviceStopFailed(message: "raw stop"),
    .serviceStartFailed(message: "raw start"),
    .persistenceFailed(message: "raw persist"),
]

private let everyState: [DaemonRecoveryState] = [
    .checking, .finishingUpdate, .restartingSupport, .ready, .deferredUntilEnabled,
    .approvalRequired(message: "raw approval"),
    .ineligible(message: "raw ineligible"),
] + everyFailure.map { .retryableFailure($0) }

@Test func everyStateThatNeedsAttentionCanSayWhatHappened() {
    for state in everyState {
        let guidance = OperationRecoveryCatalog.closedLid(state: state)
        let presentation = DaemonRecoveryPresentation(state: state)
        #expect((guidance != nil) == presentation.requiresAttention, "\(state)")
        guard let guidance, let detail = presentation.detail else { continue }
        #expect(!guidance.steps.isEmpty, "\(state)")
        #expect(!guidance.summary.contains(detail), "\(state)")
        #expect(guidance.actions.contains(.copyDetails(detail)), "\(state)")
    }
}

@Test func approvalAndIneligibleGuidanceOfferTheirOwnWayOut() {
    let approval = OperationRecoveryCatalog.closedLid(state: .approvalRequired(message: "raw"))
    #expect(approval?.actions.contains(.openLoginItems) == true)
    let ineligible = OperationRecoveryCatalog.closedLid(state: .ineligible(message: "raw"))
    #expect(ineligible?.actions.contains(.revealApplication) == true)
}
