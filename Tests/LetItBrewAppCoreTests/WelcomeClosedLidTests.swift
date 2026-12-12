import Testing
@testable import LetItBrewAppCore

@Suite struct WelcomeClosedLidTests {
    private func resolve(
        _ state: DaemonRecoveryState,
        enabled: Bool = true
    ) -> WelcomeClosedLidStatus {
        WelcomeClosedLidStatus.resolve(closedLidEnabled: enabled, recoveryState: state)
    }

    @Test func aFreshInstallAsksToTurnTheServiceOn() {
        let status = resolve(.retryableFailure(.explicitSetupRequired(message: "Choose Set Up")))
        #expect(status.state == .notSetUp)
        #expect(status.action == .turnOn)
    }

    @Test func turnedOffInSettingsAlsoAsksToTurnItOn() {
        #expect(resolve(.deferredUntilEnabled, enabled: false).action == .turnOn)
        #expect(resolve(.ready, enabled: false).state == .notSetUp)
    }

    @Test func waitingForMacOSApprovalOffersSystemSettings() {
        let status = resolve(.approvalRequired(message: "Allow in Login Items"))
        #expect(status.state == .waitingForApproval)
        #expect(status.action == .openSystemSettings)
    }

    @Test func runningServiceIsAllowedWithNothingToDo() {
        let status = resolve(.ready)
        #expect(status.state == .allowed)
        #expect(status.action == nil)
    }

    @Test(arguments: [DaemonRecoveryState.checking, .finishingUpdate, .restartingSupport])
    func inFlightStatesShowChecking(state: DaemonRecoveryState) {
        #expect(resolve(state).state == .checking)
        #expect(resolve(state).action == nil)
    }

    @Test func otherFailuresOfferTryAgain() {
        let status = resolve(.retryableFailure(.handshakeTimedOut))
        #expect(status.state == .problem)
        #expect(status.action == .tryAgain)
    }

    @Test func ineligibleCopyHasNoAction() {
        let status = resolve(.ineligible(message: "Run from Applications"))
        #expect(status.state == .problem)
        #expect(status.action == nil)
    }

    @Test func copySaysClosedLidServiceNeverHelperOrDaemon() {
        let states: [DaemonRecoveryState] = [
            .checking, .ready, .approvalRequired(message: ""),
            .retryableFailure(.explicitSetupRequired(message: "")),
            .retryableFailure(.handshakeTimedOut), .ineligible(message: ""),
        ]
        for state in states {
            let status = resolve(state)
            for text in [status.label, status.detail] {
                #expect(!text.localizedCaseInsensitiveContains("helper"))
                #expect(!text.localizedCaseInsensitiveContains("daemon"))
            }
        }
    }

    @Test func waitingForTheSwitchShowsTheLoginItemsGuide() {
        #expect(resolve(.approvalRequired(message: "")).showsLoginItemsGuide(afterWaiting: false))
    }

    @Test func theGuideStaysToTickItselfOnceTheSwitchIsSeen() {
        #expect(resolve(.ready).showsLoginItemsGuide(afterWaiting: true))
    }

    @Test func anAlreadyAllowedServiceSkipsTheGuide() {
        #expect(!resolve(.ready).showsLoginItemsGuide(afterWaiting: false))
    }

    @Test func aFailureAfterWaitingLeavesTheGuideForTheStatusRow() {
        #expect(!resolve(.retryableFailure(.handshakeTimedOut)).showsLoginItemsGuide(afterWaiting: true))
        #expect(!resolve(.deferredUntilEnabled, enabled: false).showsLoginItemsGuide(afterWaiting: true))
    }

    @Test(arguments: [
        (DaemonRecoveryState.deferredUntilEnabled, "Turn On Closed Lid"),
        (.checking, "Checking…"),
        (.approvalRequired(message: ""), "Open Login Items"),
        (.ready, "Continue"),
        (.retryableFailure(.handshakeTimedOut), "Try Again"),
        (.ineligible(message: ""), "Continue"),
    ])
    func theButtonNamesTheNextAction(state: DaemonRecoveryState, title: String) {
        #expect(resolve(state).primaryTitle == title)
    }

    @Test func theLeadSaysLoginItemsWillOpenUntilTheServiceIsSetUp() {
        #expect(resolve(.deferredUntilEnabled).lead == "Your agents can keep working when you close your MacBook.\nSnoozy will open Login Items so you can allow it.")
    }

    @Test func theLeadGivesTheStatusWhileCheckingAndOnceAllowed() {
        #expect(resolve(.checking).lead == "Your agents can keep working when you close your MacBook.\nSnoozy is checking the closed-lid service.")
        #expect(resolve(.ready).lead == "Your agents can keep working when you close your MacBook.\nYou’re all set.")
    }

    @Test(arguments: [DaemonRecoveryState.retryableFailure(.handshakeTimedOut), .ineligible(message: "")])
    func aProblemLeavesItsExplanationToTheRowBelow(state: DaemonRecoveryState) {
        #expect(resolve(state).lead == "Your agents can keep working when you close your MacBook.")
    }
}
