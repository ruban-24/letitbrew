import Foundation
import Testing
@testable import LetItBrewAppCore

private func wording(_ major: Int, _ minor: Int = 0, _ patch: Int = 0) -> LoginItemsWording {
    .resolve(macOS: OperatingSystemVersion(majorVersion: major, minorVersion: minor, patchVersion: patch))
}

@Suite struct LoginItemsWordingTests {
    @Test func sonomaNamesTheLoginItemsPaneAndAllowInTheBackground() {
        #expect(wording(14, 6).pane == "Login Items")
        #expect(wording(14, 6).section == "Allow in the Background")
        #expect(wording(14, 6).turnOnStep == "Under Allow in the Background, turn on Snoozy.")
    }

    @Test func sequoiaNamesTheExtensionsPaneAndAllowInTheBackground() {
        #expect(wording(15).pane == "Login Items & Extensions")
        #expect(wording(15).section == "Allow in the Background")
    }

    @Test func theObservedReleaseNamesAppBackgroundActivityOnEveryPatch() {
        for patch in [0, 1] {
            #expect(wording(27, 2, patch).pane == "Login Items & Extensions")
            #expect(wording(27, 2, patch).section == "App Background Activity")
            #expect(wording(27, 2, patch).turnOnStep == "Under App Background Activity, turn on Snoozy.")
        }
    }

    @Test(arguments: [(26, 0), (26, 4), (27, 0), (27, 1), (27, 3)])
    func anUnconfirmedReleaseNamesNoSection(major: Int, minor: Int) {
        let wording = wording(major, minor)
        #expect(wording.pane == "Login Items & Extensions")
        #expect(wording.section == nil)
        #expect(wording.turnOnStep == "Find Snoozy in the background activity list and turn it on.")
    }

    @Test func aReleaseNobodyHasSeenFallsBackToThePlainPaneName() {
        #expect(wording(28).pane == "Login Items")
        #expect(wording(28).section == nil)
    }

    @Test func theGuideSaysWhichPaneSnoozyOpened() {
        #expect(wording(14).openedPane == "We opened General → Login Items for you.")
        #expect(wording(27, 2).openedPane == "We opened General → Login Items & Extensions for you.")
    }

    @Test func theDirectionsPutThePathBeforeTheSwitch() {
        #expect(wording(15).directions
            == "Open System Settings → General → Login Items & Extensions. Under Allow in the Background, turn on Snoozy.")
        #expect(wording(26).directions
            == "Open System Settings → General → Login Items & Extensions. Find Snoozy in the background activity list and turn it on.")
    }

    @Test func theApprovalMessageKeepsThePasswordHintAndTheAutomaticReturn() {
        #expect(wording(27, 2).approvalInstructions
            == "Open System Settings → General → Login Items & Extensions. Under App Background Activity, turn on Snoozy. macOS may ask for an administrator password or Touch ID. Return to Snoozy when you’re done; it will check automatically.")
    }

    @Test func voiceOverHearsThePaneAndSectionOrTheFallbackStep() {
        #expect(wording(27, 2).spokenGuide
            == "In Login Items & Extensions, under App Background Activity, turn on the switch next to Snoozy.")
        #expect(wording(26).spokenGuide == "Find Snoozy in the background activity list and turn it on.")
    }

    @Test func removalTurnsTheBackgroundEntryOffWhereverItIs() {
        #expect(wording(14).turnOffStep == "If Snoozy appears under Allow in the Background, turn it off.")
        #expect(wording(26).turnOffStep == "If Snoozy appears in the background activity list, turn it off.")
        #expect(wording(27, 2).removalInstructions
            == "Open System Settings → General → Login Items & Extensions. Under Open at Login, select Snoozy and click Remove (–). If Snoozy appears under App Background Activity, turn it off.")
    }

    @Test func theOpenAtLoginHintNeverNamesTheBackgroundSection() {
        #expect(wording(27, 2).openAtLoginHint
            == "Opens System Settings → General → Login Items & Extensions. Look for Snoozy under Open at Login.")
    }
}

@Suite struct LoginItemsWordingInGuidanceTests {
    private let observed = wording(27, 2)
    private let unconfirmed = wording(26)

    private func steps(_ guidance: RecoveryGuidance?) -> [String] {
        guidance?.steps.map(\.text) ?? []
    }

    @Test func welcomeWaitsWithTheFullPathAndTheSwitch() {
        func detail(_ wording: LoginItemsWording) -> String {
            WelcomeClosedLidStatus.resolve(
                closedLidEnabled: true,
                recoveryState: .approvalRequired(message: ""),
                wording: wording
            ).detail
        }
        #expect(detail(observed)
            == "Open System Settings → General → Login Items & Extensions. Under App Background Activity, turn on Snoozy.")
        #expect(detail(unconfirmed)
            == "Open System Settings → General → Login Items & Extensions. Find Snoozy in the background activity list and turn it on.")
    }

    @Test func theApprovalStepsMatchTheButtonAndMentionTouchID() {
        let approval = DaemonRecoveryState.approvalRequired(message: "raw")
        #expect(steps(OperationRecoveryCatalog.closedLid(state: approval, wording: observed)) == [
            "Click Open Background Items…",
            "Under App Background Activity, turn on Snoozy. If macOS asks, use Touch ID or enter your password.",
            "Come back to Snoozy. It checks again by itself.",
        ])
        #expect(steps(OperationRecoveryCatalog.closedLid(state: approval, wording: unconfirmed))[1]
            == "Find Snoozy in the background activity list and turn it on. If macOS asks, use Touch ID or enter your password.")
    }

    @Test(arguments: [
        DaemonRecoveryFailure.explicitSetupRequired(message: "raw"),
        .serviceStartFailed(message: "raw"),
    ])
    func setupAndStartFailuresSayWhereMacOSAsks(failure: DaemonRecoveryFailure) {
        let state = DaemonRecoveryState.retryableFailure(failure)
        #expect(steps(OperationRecoveryCatalog.closedLid(state: state, wording: observed)).contains(
            "If macOS asks, open Login Items & Extensions. Under App Background Activity, turn on Snoozy."
        ))
        #expect(steps(OperationRecoveryCatalog.closedLid(state: state, wording: wording(14))).contains(
            "If macOS asks, open Login Items. Under Allow in the Background, turn on Snoozy."
        ))
    }

    @Test func removingTheLoginItemCoversOpenAtLoginAndTheBackgroundEntry() {
        func loginItem(_ wording: LoginItemsWording) -> [String] {
            steps(OperationRecoveryCatalog.uninstall(step: .disableLaunchAtLogin, diagnostic: nil, wording: wording))
        }
        #expect(loginItem(observed) == [
            "Open Login Items & Extensions in System Settings.",
            "Remove Snoozy from Open at Login. If Snoozy appears under App Background Activity, turn it off.",
        ])
        #expect(loginItem(unconfirmed)[1]
            == "Remove Snoozy from Open at Login. If Snoozy appears in the background activity list, turn it off.")
    }
}
