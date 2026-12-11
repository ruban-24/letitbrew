import Testing
@testable import LetItBrewAppCore

@Suite struct WelcomeFlowRuleTests {
    @Test func firstLaunchFromApplicationsStartsAtHello() {
        #expect(WelcomeFlow.decide(
            done: false,
            savedStep: nil,
            isLoginLaunch: false,
            runsFromApplications: true
        ) == .show(.hello))
    }

    @Test func ordinaryLaunchResumesAtTheSavedStep() {
        #expect(WelcomeFlow.decide(
            done: false, savedStep: "agents", isLoginLaunch: false, runsFromApplications: true
        ) == .show(.agents))
    }

    @Test func unreadableSavedStepStartsAtHello() {
        #expect(WelcomeFlow.decide(
            done: false, savedStep: "rename", isLoginLaunch: false, runsFromApplications: true
        ) == .show(.hello))
    }

    @Test func finishedFlowShowsNothing() {
        #expect(WelcomeFlow.decide(
            done: true, savedStep: "done", isLoginLaunch: false, runsFromApplications: true
        ) == .nothing)
    }

    @Test(arguments: [
        (false, false), (false, true), (true, false), (true, true),
    ])
    func loginLaunchNeverShowsAnything(done: Bool, runsFromApplications: Bool) {
        #expect(WelcomeFlow.decide(
            done: done, savedStep: "closedLid", isLoginLaunch: true,
            runsFromApplications: runsFromApplications
        ) == .nothing)
    }

    @Test(arguments: [false, true])
    func outsideApplicationsShowsOnlyTheMoveScreen(done: Bool) {
        #expect(WelcomeFlow.decide(
            done: done, savedStep: "agents", isLoginLaunch: false, runsFromApplications: false
        ) == .moveToApplications)
    }
}

@Suite struct WelcomeStepTransitionTests {
    @Test func continueWalksTheFiveStepsInOrder() {
        #expect(WelcomeStep.hello.next == .lookAndPlacement)
        #expect(WelcomeStep.lookAndPlacement.next == .agents)
        #expect(WelcomeStep.agents.next == .closedLid)
        #expect(WelcomeStep.closedLid.next == .done)
        #expect(WelcomeStep.done.next == nil)
    }

    @Test func backReturnsToThePreviousStepAndHelloHasNoBack() {
        #expect(WelcomeStep.hello.previous == nil)
        #expect(WelcomeStep.lookAndPlacement.previous == .hello)
        #expect(WelcomeStep.agents.previous == .lookAndPlacement)
        #expect(WelcomeStep.closedLid.previous == .agents)
        #expect(WelcomeStep.done.previous == .closedLid)
    }

    @Test func stepsAreNumberedOneToFive() {
        #expect(WelcomeStep.hello.number == 1)
        #expect(WelcomeStep.done.number == 5)
        #expect(WelcomeStep.count == 5)
    }

    @Test func aSavedStepResumesWhereTheUserLeft() {
        let saved = WelcomeStep.hello.next!.next!.rawValue
        #expect(WelcomeFlow.decide(
            done: false, savedStep: saved, isLoginLaunch: false, runsFromApplications: true
        ) == .show(.agents))
    }
}
