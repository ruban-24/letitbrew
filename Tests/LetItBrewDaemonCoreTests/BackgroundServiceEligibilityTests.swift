import Foundation
import Testing
@testable import LetItBrewDaemonCore

@Test func onlyDirectApplicationsChildrenMayManageBackgroundServices() {
    #expect(BackgroundServiceEligibility.mayManageBackgroundServices(
        bundleURL: URL(fileURLWithPath: "/Applications/Snoozy.app"),
        bundleIdentifier: "com.ruban24.snoozy"
    ))
    #expect(BackgroundServiceEligibility.mayManageBackgroundServices(
        bundleURL: URL(fileURLWithPath: "/Applications/Snoozy Dev.app"),
        bundleIdentifier: "com.ruban24.snoozy.dev"
    ))
    #expect(!BackgroundServiceEligibility.mayManageBackgroundServices(
        bundleURL: URL(fileURLWithPath: "/tmp/Snoozy.app"),
        bundleIdentifier: "com.ruban24.snoozy"
    ))
    #expect(!BackgroundServiceEligibility.mayManageBackgroundServices(
        bundleURL: URL(fileURLWithPath: "/Applications/Tools/Snoozy.app"),
        bundleIdentifier: "com.ruban24.snoozy"
    ))
}

@Test func lookalikeIdentifiersAndNonAppBundlesAreRejected() {
    #expect(!BackgroundServiceEligibility.mayManageBackgroundServices(
        bundleURL: URL(fileURLWithPath: "/Applications/Snoozy.app"),
        bundleIdentifier: "com.ruban24.snoozy.evil"
    ))
    #expect(!BackgroundServiceEligibility.mayManageBackgroundServices(
        bundleURL: URL(fileURLWithPath: "/Applications/Snoozy"),
        bundleIdentifier: "com.ruban24.snoozy"
    ))
}

@Test func serviceManagementRequiresTheLiveExpectedSigningIdentity() {
    let productionURL = URL(fileURLWithPath: "/Applications/Snoozy.app")
    let production = RuntimeSigningIdentity(
        identifier: "com.ruban24.snoozy",
        teamIdentifier: BackgroundServiceEligibility.expectedTeamIdentifier
    )
    #expect(BackgroundServiceEligibility.mayManageBackgroundServices(
        bundleURL: productionURL,
        bundleIdentifier: production.identifier,
        signingIdentity: production
    ))

    for identity in [
        RuntimeSigningIdentity(
            identifier: "com.ruban24.snoozy.dev",
            teamIdentifier: BackgroundServiceEligibility.expectedTeamIdentifier
        ),
        RuntimeSigningIdentity(
            identifier: "com.ruban24.snoozy",
            teamIdentifier: "ATTACKERTEAM"
        ),
    ] {
        #expect(!BackgroundServiceEligibility.mayManageBackgroundServices(
            bundleURL: productionURL,
            bundleIdentifier: "com.ruban24.snoozy",
            signingIdentity: identity
        ))
    }
}
