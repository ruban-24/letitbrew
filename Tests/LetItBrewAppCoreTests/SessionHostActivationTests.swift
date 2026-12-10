import Testing
@testable import LetItBrewAppCore

@Test func asksAsTheAppLetItBrewYieldedToFirst() {
    var requests: [Bool] = []

    #expect(SessionHostActivation.bringForward { requests.append($0); return true })
    #expect(requests == [true])
}

@Test func asksDirectlyWhenMacOSRefusesTheYieldedActivation() {
    var requests: [Bool] = []

    #expect(SessionHostActivation.bringForward { requests.append($0); return !$0 })
    #expect(requests == [true, false])
}

@Test func reportsFailureWhenMacOSRefusesEveryRequest() {
    #expect(!SessionHostActivation.bringForward { _ in false })
}
