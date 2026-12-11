import Testing
@testable import LetItBrewAppCore

@Test func aRecoveryStartsAtOnceWhenNoneIsRunning() {
    var requests = DaemonRecoveryRequests()
    #expect(requests.request(.automaticLaunch, whileRunning: false) == .automaticLaunch)
    #expect(requests.next() == nil)
}

@Test func turnOnDuringAnAutomaticRecoveryRunsSetUpWhenItEnds() {
    var requests = DaemonRecoveryRequests()

    #expect(requests.request(.userRequestedSetup, whileRunning: true) == nil)
    #expect(requests.request(.automaticLaunch, whileRunning: true) == nil)
    #expect(requests.next() == .userRequestedSetup)
    #expect(requests.next() == nil)
}

@Test func anAutomaticRequestDuringARecoveryIsDropped() {
    var requests = DaemonRecoveryRequests()

    #expect(requests.request(.automaticLaunch, whileRunning: true) == nil)
    #expect(requests.next() == nil)
}

@Test func aRunWithSetUpQueuedBehindItIsSuperseded() {
    var requests = DaemonRecoveryRequests()
    #expect(!requests.runningIsSuperseded)

    _ = requests.request(.userRequestedSetup, whileRunning: true)
    #expect(requests.runningIsSuperseded)

    _ = requests.next()
    #expect(!requests.runningIsSuperseded)
}

@Test func anActivationDuringTurnOnNeitherQueuesNorSupersedesIt() {
    var requests = DaemonRecoveryRequests()

    #expect(requests.request(.appActivated, whileRunning: true) == nil)
    #expect(!requests.runningIsSuperseded)
    #expect(requests.next() == nil)
}

@Test func aRecheckDuringARecoveryIsDroppedWithoutSupersedingIt() {
    var requests = DaemonRecoveryRequests()

    #expect(requests.request(.recheck, whileRunning: true) == nil)
    #expect(!requests.runningIsSuperseded)
    #expect(requests.next() == nil)
}
