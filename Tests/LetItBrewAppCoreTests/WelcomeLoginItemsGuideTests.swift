import Foundation
import Testing
@testable import LetItBrewAppCore

@Suite struct WelcomeLoginItemsGuideTests {
    private func steps(_ major: Int, _ minor: Int = 0, opened: Bool = true) -> [String] {
        LoginItemsWording
            .resolve(macOS: OperatingSystemVersion(majorVersion: major, minorVersion: minor, patchVersion: 0))
            .welcomeSteps(opened: opened)
    }

    @Test func afterOpeningThePaneTheStepsNameThePaneAndItsSection() {
        #expect(steps(27, 2) == [
            "We opened General → Login Items & Extensions for you.",
            "Under App Background Activity, turn on Snoozy.\nIf macOS asks, use Touch ID or enter your password.",
            "Return here. Snoozy will detect the change.",
        ])
    }

    @Test func beforeOpeningThePaneTheFirstStepPointsToTheButton() {
        #expect(steps(27, 2, opened: false).first == "Click Open Login Items below.")
        #expect(steps(27, 2, opened: false).dropFirst() == steps(27, 2).dropFirst())
    }

    @Test func anUnconfirmedReleaseNeverNamesASection() {
        #expect(steps(26)[1] == "Find Snoozy in the background activity list and turn it on.\nIf macOS asks, use Touch ID or enter your password.")
    }
}
