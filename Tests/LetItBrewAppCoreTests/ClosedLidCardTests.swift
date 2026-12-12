import Testing
@testable import LetItBrewAppCore

@Test func closedLidCardWhenTheServiceRuns() {
    let card = ClosedLidCard(closedLidEnabled: true, recoveryState: .ready)
    #expect(card.title == "Closed lid is on")
    #expect(card.status == "Service running normally")
    #expect(card.explanation == "Your agents keep working when you close the lid. Your Mac can sleep when they finish.")
}

@Test func closedLidCardWhenClosedLidIsOff() {
    let card = ClosedLidCard(closedLidEnabled: false, recoveryState: .deferredUntilEnabled)
    #expect(card.title == "Closed lid is off")
    #expect(card.status == "Service not in use")
    #expect(card.explanation == "Turn it on below to keep your agents working when you close the lid.")
}

@Test(arguments: [
    (DaemonRecoveryState.checking, "Checking closed-lid support…"),
    (.finishingUpdate, "Finishing update…"),
    (.restartingSupport, "Restarting closed-lid support…"),
])
func closedLidCardNamesTheWorkInProgress(state: DaemonRecoveryState, status: String) {
    let card = ClosedLidCard(closedLidEnabled: true, recoveryState: state)
    #expect(card.title == "Closed lid is on")
    #expect(card.status == status)
}

@Test(arguments: [
    DaemonRecoveryFailure.automaticRefreshAlreadyAttempted(message: "Tried once."),
    .upgradePreparationFailed(message: "Could not prepare."),
])
func closedLidCardSaysAStalledUpdateStopped(failure: DaemonRecoveryFailure) {
    let card = ClosedLidCard(closedLidEnabled: true, recoveryState: .retryableFailure(failure))
    #expect(card.title == "Closed lid needs attention")
    #expect(card.status == "The closed-lid service update stopped.")
    #expect(card.explanation == "Snoozy can keep your Mac awake only while the lid is open.")
}

@Test(arguments: [
    (DaemonRecoveryState.approvalRequired(message: "Pending."), "macOS needs your OK before the service can run"),
    (.ineligible(message: "Wrong folder."), "This copy of Snoozy can't run the closed-lid service"),
    (.retryableFailure(.explicitSetupRequired(message: "Set up.")), "The service isn't set up on this Mac yet"),
    (.retryableFailure(.handshakeTimedOut), "Snoozy can't reach the service, so it can't hold the Mac awake"),
])
func closedLidCardGivesTheReasonForOtherFailures(state: DaemonRecoveryState, status: String) {
    let card = ClosedLidCard(closedLidEnabled: true, recoveryState: state)
    #expect(card.title == "Closed lid needs attention")
    #expect(card.status == status)
}

@Test func closedLidCardIgnoresFailuresWhileClosedLidIsOff() {
    let card = ClosedLidCard(closedLidEnabled: false, recoveryState: .retryableFailure(.handshakeTimedOut))
    #expect(card.title == "Closed lid is off")
    #expect(card.status == "Service not in use")
}
