import Foundation
import Testing
import LetItBrewAppCore
import LetItBrewCore

@Test(arguments: [
    (true, DaemonRecoveryState.ready, false, "Closed lid ready", NotchClosedLidStatus.Tone.ready),
    (true, .approvalRequired(message: "Allow"), false, "Closed lid not set up", .setup),
    (true, .retryableFailure(.explicitSetupRequired(message: "Choose Set Up.")), false, "Closed lid not set up", .setup),
    (true, .retryableFailure(.serviceStartFailed(message: "Launch failed")), false, "Closed lid needs attention", .attention),
    (true, .checking, false, "Checking closed lid…", .off),
    (true, .approvalRequired(message: "Allow"), true, "Checking closed lid…", .off),
    (false, .deferredUntilEnabled, false, "Closed lid off", .off),
])
func notchFooterSaysWhetherClosedLidIsReady(
    enabled: Bool,
    state: DaemonRecoveryState,
    reconnectPending: Bool,
    text: String,
    tone: NotchClosedLidStatus.Tone
) {
    let status = NotchClosedLidStatus.resolve(
        closedLidEnabled: enabled,
        recoveryState: state,
        reconnectPending: reconnectPending
    )
    #expect(status.text == text)
    #expect(status.tone == tone)
}

private let now = Date(timeIntervalSince1970: 1_700_000_000)

private func row(
    _ id: String,
    _ state: MenuSessionState,
    waitingSince: Date? = now,
    tool: String = "claude",
    pid: Int32? = 42
) -> MenuSessionPresentation {
    MenuSessionPresentationPolicy.rows(
        from: [SessionMenuInput(
            id: id, tool: tool, project: "uatproj", repositoryPath: "/work/uatproj",
            state: state, activeWorkingTime: 60, updatedAt: now, agentPID: pid,
            waitingSince: state.isWaiting || state == .working ? waitingSince : nil
        )],
        now: now
    )[0]
}

@Test func peekNeverFiresForWhatWasAlreadyWaitingWhenSnoozyStarted() {
    var trigger = NotchPeekTrigger()

    #expect(trigger.observe([row("a", .waitingForApproval)], snapshotLoaded: false).isEmpty)
    #expect(trigger.observe([row("a", .waitingForApproval)], snapshotLoaded: true).isEmpty)
    #expect(trigger.observe([row("a", .waitingForApproval)], snapshotLoaded: true).isEmpty)
}

@Test func peekFiresOnceForEachSessionThatStartsWaiting() {
    var trigger = NotchPeekTrigger()
    _ = trigger.observe([row("a", .working), row("b", .working)], snapshotLoaded: true)

    let first = trigger.observe([row("a", .waitingForApproval), row("b", .waitingForAnswer)], snapshotLoaded: true)
    #expect(first.map(\.id) == ["a", "b"])
    #expect(trigger.observe([row("a", .waitingForApproval), row("b", .waitingForAnswer)], snapshotLoaded: true).isEmpty)
}

@Test func peekFiresAgainOnlyForANewWaitNotForTheSameWaitComingBack() {
    var trigger = NotchPeekTrigger()
    _ = trigger.observe([], snapshotLoaded: true)
    #expect(trigger.observe([row("a", .waitingForApproval)], snapshotLoaded: true).map(\.id) == ["a"])

    #expect(trigger.observe([row("a", .working)], snapshotLoaded: true).isEmpty)
    #expect(trigger.observe([row("a", .waitingForApproval)], snapshotLoaded: true).isEmpty)

    let later = now.addingTimeInterval(90)
    #expect(trigger.observe([row("a", .working, waitingSince: nil)], snapshotLoaded: true).isEmpty)
    #expect(trigger.observe([row("a", .waitingForApproval, waitingSince: later)], snapshotLoaded: true)
        .map(\.id) == ["a"])
}

@Test func peekNamesTheAgentTheProjectAndWhatItIsWaitingFor() {
    #expect(NotchPeekPresentation(row("a", .waitingForApproval)) == NotchPeekPresentation(
        sessionID: "a",
        toolID: "claude",
        title: "Claude Code needs you",
        detail: "uatproj · Waiting for your approval",
        agentPID: 42
    ))
    #expect(NotchPeekPresentation(row("b", .waitingForAnswer, tool: "codex", pid: nil)).detail
        == "uatproj · Waiting for your answer")
    #expect(NotchPeekPresentation(row("b", .waitingForAnswer, tool: "codex", pid: nil)).agentPID == nil)
}

@Test func peekShowsTheFirstNewWaitOnlyWhenSnoozyLivesInTheClosedNotch() {
    let rows = [row("a", .waitingForApproval), row("b", .waitingForAnswer)]

    #expect(NotchPeekPresentation.next(newlyWaiting: rows, livesInNotch: true, panelIsOpen: false)?.sessionID == "a")
    #expect(NotchPeekPresentation.next(newlyWaiting: rows, livesInNotch: false, panelIsOpen: false) == nil)
    #expect(NotchPeekPresentation.next(newlyWaiting: rows, livesInNotch: true, panelIsOpen: true) == nil)
    #expect(NotchPeekPresentation.next(newlyWaiting: [], livesInNotch: true, panelIsOpen: false) == nil)
}
