import Testing
@testable import LetItBrewAppCore

@MainActor
@Test func opensTheHostAppThroughLaunchServicesFirst() async {
    var requests: [SessionHostActivation.Route] = []

    #expect(await SessionHostActivation.bringForward(hasBundleURL: true) { requests.append($0); return true })
    #expect(requests == [.launchServices])
}

@MainActor
@Test func fallsBackToActivationRequestsWhenLaunchServicesFails() async {
    var requests: [SessionHostActivation.Route] = []

    #expect(await SessionHostActivation.bringForward(hasBundleURL: true) {
        requests.append($0)
        return $0 == .direct
    })
    #expect(requests == [.launchServices, .yielded, .direct])
}

@MainActor
@Test func skipsLaunchServicesWhenTheHostAppHasNoBundle() async {
    var requests: [SessionHostActivation.Route] = []

    #expect(await SessionHostActivation.bringForward(hasBundleURL: false) { requests.append($0); return true })
    #expect(requests == [.yielded])
}

@MainActor
@Test func reportsFailureWhenEveryRouteFails() async {
    #expect(!(await SessionHostActivation.bringForward(hasBundleURL: true) { _ in false }))
}
