import Testing
import IOKit.pwr_mgt
@testable import LetItBrewCore

@Test func displayAndSystemAssertionsHaveIndependentLifecycles() {
    let assertion = IOKitPowerAssertion()
    #expect(assertion.setSystemHold(true, reason: "system"))
    #expect(assertion.setDisplayHold(true, reason: "display"))
    #expect(assertion.held)
    #expect(assertion.displayHeld)

    #expect(assertion.setDisplayHold(false, reason: "display release"))
    #expect(assertion.held)
    #expect(!assertion.displayHeld)

    #expect(assertion.setSystemHold(false, reason: "system release"))
    #expect(!assertion.held)
}

@Test func displayHoldIsIdempotent() {
    let assertion = IOKitPowerAssertion()
    #expect(assertion.setDisplayHold(true, reason: "first"))
    let id = assertion.displayAssertionID
    #expect(assertion.setDisplayHold(true, reason: "second"))
    #expect(assertion.displayAssertionID == id)
    #expect(assertion.setDisplayHold(false, reason: "cleanup"))
}

@Test func releaseFailureKeepsHeldTrueForTheNextTickToRetry() {
    let assertion = IOKitPowerAssertion()
    assertion.setSystemHold(true, reason: "regression test")
    #expect(assertion.held)

    let id = assertion.assertionID
    #expect(IOPMAssertionRelease(id) == kIOReturnSuccess)

    assertion.setSystemHold(false, reason: "regression test")
    #expect(assertion.held)
}

@Test func successfulReleaseClearsHeldNormally() {
    let assertion = IOKitPowerAssertion()
    assertion.setSystemHold(true, reason: "regression test")
    #expect(assertion.held)

    assertion.setSystemHold(false, reason: "regression test")
    #expect(!assertion.held)
}

@Test func setSystemHoldIsIdempotentWhenAlreadyHeld() {
    let assertion = IOKitPowerAssertion()
    assertion.setSystemHold(true, reason: "first")
    let id = assertion.assertionID
    assertion.setSystemHold(true, reason: "second")
    #expect(assertion.assertionID == id)

    assertion.setSystemHold(false, reason: "cleanup")
}
