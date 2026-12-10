import Testing
@testable import LetItBrewCore

@Test func takesTheHoldWhenWantedAndNobodyHasIt() {
    #expect(LidHold.next(desired: true, systemDisabled: false, weOwn: false) == .take)
}

@Test func leavesSomeoneElsesHoldAlone() {
    #expect(LidHold.next(desired: true, systemDisabled: true, weOwn: false) == .none)
}

@Test func doesNothingWhenWeAlreadyHoldIt() {
    #expect(LidHold.next(desired: true, systemDisabled: true, weOwn: true) == .none)
    #expect(LidHold.next(desired: true, systemDisabled: false, weOwn: true) == .none)
}

@Test func releasesOnlyWhatWeTook() {
    #expect(LidHold.next(desired: false, systemDisabled: true, weOwn: true) == .release)
    #expect(LidHold.next(desired: false, systemDisabled: false, weOwn: true) == .release)
}

@Test func neverClearsAHoldWeDidNotTake() {
    #expect(LidHold.next(desired: false, systemDisabled: true, weOwn: false) == .none)
    #expect(LidHold.next(desired: false, systemDisabled: false, weOwn: false) == .none)
}
