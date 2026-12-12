import Foundation
import Testing
@testable import LetItBrewAppCore

private let now = Date(timeIntervalSince1970: 1_000_000)

private func session(
    _ state: MenuSessionState = .working,
    active: TimeInterval = 18 * 60,
    waitingFor: TimeInterval? = nil,
    pid: Int32? = 41
) -> MenuSessionPresentation {
    let input = SessionMenuInput(
        id: "a-7f3a", tool: "codex", project: "website", repositoryPath: "/work/website", state: state,
        activeWorkingTime: active, updatedAt: now, agentPID: pid,
        waitingSince: waitingFor.map { now.addingTimeInterval(-$0) }
    )
    return MenuSessionPresentationPolicy.rows(from: [input], now: now)[0]
}

@Test func aSessionIsSpokenWithItsFolderAgentIDStateAndTime() {
    #expect(SessionSpeech.session(session(), shortID: "7f3a")
        == "website, Codex, ID 7 f 3 a, Working, active for 18 minutes")
    #expect(SessionSpeech.session(session(.monitoring, active: 3_780), shortID: "7f3a")
        == "website, Codex, ID 7 f 3 a, Monitoring background tasks, active for 1 hour 3 minutes")
}

@Test func aWaitIsSpokenWithHowLongItHasWaited() {
    #expect(SessionSpeech.session(session(.waitingForApproval, waitingFor: 125), shortID: "7f3a")
        == "website, Codex, ID 7 f 3 a, Needs your approval, waiting for 2 minutes")
    #expect(SessionSpeech.session(session(.waitingForAnswer), shortID: "7f3a")
        == "website, Codex, ID 7 f 3 a, Waiting for your answer")
}

@Test func controlsSayWhatTheyDoBeforeTheSession() {
    #expect(SessionSpeech.stopTracking(session(), shortID: "7f3a")
        == "Stop tracking, website, Codex, ID 7 f 3 a, Working, active for 18 minutes")
    #expect(SessionSpeech.openControl(session(), shortID: "7f3a")
        == "website, Codex, ID 7 f 3 a, Working, active for 18 minutes")
    #expect(SessionSpeech.openControl(session(pid: nil), shortID: "7f3a")
        == "Show details, website, Codex, ID 7 f 3 a, Working, active for 18 minutes, terminal unavailable")
}

@Test func aFolderIsSpokenWithItsPathOnlyWhenItsNameRepeats() {
    #expect(SessionSpeech.folder(project: "app", path: "/a/app", count: 1, repeats: false) == "app, 1 session")
    #expect(SessionSpeech.folder(project: "app", path: "/a/app", count: 3, repeats: true) == "app, /a/app, 3 sessions")
}

@Test(arguments: [
    (59.0, "<1m", "less than one minute"),
    (60, "1m", "1 minute"),
    (3_600, "1h", "1 hour"),
    (7_260, "2h 1m", "2 hours 1 minute"),
    (86_400, "1d", "1 day"),
    (200_000, "2d", "2 days"),
    (-5, "<1m", "less than one minute"),
])
func durationsAreShownAndSpoken(interval: TimeInterval, text: String, spoken: String) {
    #expect(MenuDurationText(interval).text == text)
    #expect(MenuDurationText(interval).spoken == spoken)
}
