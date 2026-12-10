import Testing
@testable import LetItBrewAppCore

@Test func bringsEveryHostWindowForwardAfterLetItBrewYields() {
    var sent: [SessionHostActivationRequest] = []

    #expect(SessionHostActivation.bringForward { sent.append($0); return true })
    #expect(sent == [SessionHostActivationRequest(fromLetItBrew: true, allWindows: true)])
}

@Test func asksDirectlyWhenMacOSRefusesTheYieldedActivation() {
    var sent: [SessionHostActivationRequest] = []

    #expect(SessionHostActivation.bringForward { sent.append($0); return !$0.fromLetItBrew })
    #expect(sent == [
        SessionHostActivationRequest(fromLetItBrew: true, allWindows: true),
        SessionHostActivationRequest(fromLetItBrew: false, allWindows: true),
    ])
}

@Test func reportsFailureWhenMacOSRefusesEveryRequest() {
    #expect(!SessionHostActivation.bringForward { _ in false })
}
