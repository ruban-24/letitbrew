import Foundation
import Testing
@testable import LetItBrewAppCore

@Test func directApplicationBundlesAreEligibleForAutomaticHookWrites() {
    for path in [
        "/Applications/Snoozy.app",
        "/Applications/Snoozy Dev.app",
        "/Applications/A Renamed Snoozy.app",
    ] {
        #expect(AutomaticHookMutationPolicy.evaluate(
            appBundleURL: URL(fileURLWithPath: path)
        ) == .eligible)
    }
}

@Test func ephemeralNestedAndNonBundleLaunchesAreReadOnly() {
    let paths = [
        "/tmp/DerivedData/Build/Products/Debug/Snoozy.app",
        "/Users/test/Downloads/Snoozy.app",
        "/Volumes/Snoozy/Snoozy.app",
        "/private/var/folders/AppTranslocation/Snoozy.app",
        "/Applications/Utilities/Snoozy.app",
        "/Applications/Snoozy.app/Contents/MacOS/LetItBrew",
        "/Applications/Snoozy",
    ]

    for path in paths {
        let result = AutomaticHookMutationPolicy.evaluate(
            appBundleURL: URL(fileURLWithPath: path)
        )
        guard case .actionNeeded(let details) = result else {
            Issue.record("Expected read-only Action needed for \(path)")
            continue
        }
        #expect(details.joined(separator: " ").contains("/Applications"))
        #expect(details.joined(separator: " ").contains("Refresh Connections"))
    }
}

@Test func dotSegmentsCannotMakeANestedBundleLookDirectlyInstalled() {
    let nested = URL(fileURLWithPath: "/Applications/Utilities/../Utilities/Snoozy.app")

    #expect(AutomaticHookMutationPolicy.evaluate(appBundleURL: nested).isEligible == false)
}
