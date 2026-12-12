import Foundation
import Testing
import LetItBrewAppCore
import LetItBrewCore

private let now = Date(timeIntervalSince1970: 1_700_000_000)
private let awakeSince = now.addingTimeInterval(-5_160)

private func clock(_ date: Date) -> String {
    date == now.addingTimeInterval(-600) ? "6:58 pm" : "other"
}

private func rows(_ states: [MenuSessionState]) -> [MenuSessionPresentation] {
    MenuSessionPresentationPolicy.rows(
        from: states.enumerated().map {
            SessionMenuInput(id: "s\($0.offset)", tool: $0.offset == 0 ? "claude" : "codex",
                             project: "app", repositoryPath: "/work/app", state: $0.element,
                             activeWorkingTime: 60, updatedAt: now)
        },
        now: now
    )
}

private func header(
    _ state: MenuHeaderState,
    awakeSince: Date? = awakeSince,
    lastStretch: DateInterval? = nil,
    rows: [MenuSessionPresentation] = [],
    holdCount: Int = 0,
    releaseConstraint: MenuHeaderCopy.ReleaseConstraint? = nil,
    manualSessionDetail: String? = nil,
    batteryPercentOnBattery: Int? = nil
) -> MenuHeaderPresentation {
    MenuHeaderPresentationPolicy.resolve(
        MenuHeaderInput(
            state: state,
            awakeSince: awakeSince,
            lastStretch: lastStretch,
            rows: rows,
            holdCount: holdCount,
            releaseConstraint: releaseConstraint,
            manualSessionDetail: manualSessionDetail,
            batteryPercentOnBattery: batteryPercentOnBattery
        ),
        formatTime: clock
    )
}

@Test func awakeHeaderShowsHowLongTheMacHasBeenAwakeAndWhoIsWorking() {
    let presentation = header(.awake, rows: rows([.working, .working]))

    #expect(presentation.eyebrow == "AWAKE FOR")
    #expect(presentation.headline == .awakeFor(since: awakeSince))
    #expect(presentation.detail == "2 agents working")
    #expect(presentation.notchDetail == "2 agents")
    #expect(!presentation.needsYou)
    #expect(presentation.agentToolIDs == ["claude", "codex"])
}

@Test func needsYouHeaderLeadsWithTheWaitingAgents() {
    let one = header(.awake, rows: rows([.waitingForApproval, .working]))
    #expect(one.eyebrow == "AWAKE FOR")
    #expect(one.detail == "1 agent needs you · 1 working")
    #expect(one.notchDetail == "2 agents · 1 needs you")
    #expect(one.needsYou)

    let two = header(.awake, rows: rows([.waitingForAnswer, .waitingForApproval, .working, .working]))
    #expect(two.detail == "2 agents need you · 2 working")
    #expect(two.notchDetail == "4 agents · 2 need you")
}

@Test func idleHeaderSaysTheMacCanSleepAndRecallsTheLastStretch() {
    let stretch = DateInterval(start: now.addingTimeInterval(-5_760), end: now.addingTimeInterval(-600))
    let presentation = header(.idle, awakeSince: nil, lastStretch: stretch)

    #expect(presentation.eyebrow == "NO AGENTS WORKING")
    #expect(presentation.headline == .text("Your Mac can sleep"))
    #expect(presentation.detail == "Last kept awake 1h 26m · ended 6:58 pm")
    #expect(presentation.notchDetail == "Last kept awake 1h 26m · ended 6:58 pm")
    #expect(!presentation.needsYou)
    #expect(presentation.agentToolIDs.isEmpty)
}

@Test func idleHeaderDropsTheLastStretchLineWhenThereIsNone() {
    let presentation = header(.idle, awakeSince: nil, lastStretch: nil)

    #expect(presentation.headline == .text("Your Mac can sleep"))
    #expect(presentation.detail == nil)
    #expect(presentation.notchDetail == nil)
}

@Test func pausedHeaderSaysTheMacSleepsAsUsualEvenWithAgentsWorking() {
    let stretch = DateInterval(start: now.addingTimeInterval(-5_760), end: now.addingTimeInterval(-600))
    let presentation = header(.paused, awakeSince: nil, lastStretch: stretch, rows: rows([.working]))

    #expect(presentation.eyebrow == "PAUSED")
    #expect(presentation.headline == .text("Snoozy is paused"))
    #expect(presentation.detail == "Your Mac sleeps as usual")
    #expect(presentation.notchDetail == "Your Mac sleeps as usual")
    #expect(!presentation.needsYou)
    #expect(presentation.agentToolIDs.isEmpty)
}

@Test(arguments: [
    (MenuHeaderCopy.ReleaseConstraint.battery(percent: 18), "Battery limit reached"),
    (.connectedPowerOnly, "Running on battery"),
    (.lowPowerMode, "Low Power Mode is on"),
    (.thermal, "Mac is too warm"),
    (.powerUnavailable, "Power status unavailable"),
])
func releasedHoldHeaderNamesWhatLetTheMacSleep(
    constraint: MenuHeaderCopy.ReleaseConstraint,
    title: String
) {
    let presentation = header(.idle, awakeSince: nil, rows: rows([.working, .working]), releaseConstraint: constraint)

    #expect(presentation.eyebrow == "SLEEP HOLD RELEASED")
    #expect(presentation.headline == .text(title))
    #expect(presentation.detail == "2 agents working")
    #expect(presentation.agentToolIDs == ["claude", "codex"])
}

@Test func idleHeaderPointsAtAgentsThatAreWaitingForYou() {
    let stretch = DateInterval(start: now.addingTimeInterval(-5_760), end: now.addingTimeInterval(-600))
    let presentation = header(.idle, awakeSince: nil, lastStretch: stretch, rows: rows([.waitingForAnswer]))

    #expect(presentation.eyebrow == "NO AGENTS WORKING")
    #expect(presentation.headline == .text("Your Mac can sleep"))
    #expect(presentation.detail == "1 agent needs you")
    #expect(presentation.needsYou)
}

@Test func awakeHeaderCountsMonitoringAgentsAndHoldingCommands() {
    #expect(header(.awake, holdCount: 1).detail == "1 command holding")
    #expect(header(.awake, holdCount: 2).detail == "2 commands holding")
    #expect(header(.awake, holdCount: 1).notchDetail == "1 command holding")
    #expect(header(.awake, rows: rows([.monitoring])).detail == "1 agent monitoring")
    #expect(header(.awake, rows: rows([.working, .monitoring]), holdCount: 1).detail
        == "1 agent working · 1 monitoring · 1 command holding")
    #expect(header(.awake, rows: rows([.working, .monitoring]), holdCount: 1).notchDetail
        == "2 agents · 1 command holding")
    #expect(header(.awake, rows: rows([.waitingForAnswer]), holdCount: 2).detail
        == "1 agent needs you · 2 commands holding")
    #expect(header(.awake).detail == "No agents working")
    #expect(header(.awake).notchDetail == "No agents working")
}

@Test func aKeepAwakeSessionExplainsItselfInTheMenuHeader() {
    let asked = header(.awake, rows: rows([.working]),
                       manualSessionDetail: "You asked to keep it awake until 9:00 pm · 1 agent is working")
    #expect(asked.detail == "You asked to keep it awake until 9:00 pm · 1 agent is working")
    #expect(asked.notchDetail == "1 agent")

    let heldBack = header(.idle, awakeSince: nil, releaseConstraint: .lowPowerMode,
                          manualSessionDetail: "Your keep-awake session is held back")
    #expect(heldBack.headline == .text("Low Power Mode is on"))
    #expect(heldBack.detail == "Your keep-awake session is held back")
}

@Test func awakeWithoutARecordedStartSaysSoInsteadOfATime() {
    let presentation = header(.awake, awakeSince: nil, rows: rows([.working]))

    #expect(presentation.eyebrow == "AWAKE")
    #expect(presentation.headline == .text("Keeping your Mac awake"))
    #expect(presentation.detail == "1 agent working")
}

@Test func theMenuMovesSessionsAboveKeepAwakeWhenAnAgentNeedsYou() {
    #expect(MenuSectionOrderPolicy.sections(surface: .menu, hasWaiting: false)
        == [.header, .keepAwake, .notices, .board, .alertsTip, .footer])
    #expect(MenuSectionOrderPolicy.sections(surface: .menu, hasWaiting: true)
        == [.header, .board, .keepAwake, .notices, .alertsTip, .footer])
}

@Test func theNotchPanelPutsSetupFirstThenSessionsThenKeepAwake() {
    #expect(MenuSectionOrderPolicy.sections(surface: .notch, hasWaiting: false)
        == [.header, .notices, .board, .keepAwake, .alertsTip, .footer])
    #expect(MenuSectionOrderPolicy.sections(surface: .notch, hasWaiting: true)
        == [.header, .notices, .board, .keepAwake, .alertsTip, .footer])
}

@Test func awakeHeaderAddsTheBatteryLevelWhenRunningOnBattery() {
    let presentation = header(.awake, rows: rows([.working, .working]), batteryPercentOnBattery: 89)

    #expect(presentation.batteryPercent == 89)
    #expect(presentation.notchDetail == "2 agents")
    #expect(presentation.detail == "2 agents working")
}

@Test func headerLeavesTheBatteryOutOnPowerAndWhenNotAwake() {
    #expect(header(.awake, rows: rows([.working])).batteryPercent == nil)
    #expect(header(.awake, rows: rows([.working])).notchDetail == "1 agent")

    let paused = header(.paused, awakeSince: nil, rows: rows([.working]), batteryPercentOnBattery: 89)
    #expect(paused.batteryPercent == nil)
    #expect(paused.notchDetail == "Your Mac sleeps as usual")

    let idle = header(.idle, awakeSince: nil, batteryPercentOnBattery: 89)
    #expect(idle.batteryPercent == nil)
}

@Test func waitingAgentsOutrankAKeepAwakeSessionInTheHeader() {
    let waiting = header(
        .awake,
        rows: rows([.waitingForApproval, .working]),
        manualSessionDetail: "You asked to keep it awake · 1 agent is working · 1 waiting"
    )
    #expect(waiting.detail == "1 agent needs you · 1 working")

    let working = header(
        .awake,
        rows: rows([.working]),
        manualSessionDetail: "You asked to keep it awake · 1 agent is working"
    )
    #expect(working.detail == "You asked to keep it awake · 1 agent is working")
}

@Test func onlyAnActiveSleepHoldMarksTheHeaderLive() {
    #expect(header(.awake).isLive)
    #expect(header(.awake, awakeSince: nil).isLive)
    #expect(!header(.idle, awakeSince: nil).isLive)
    #expect(!header(.idle, awakeSince: nil, releaseConstraint: .thermal).isLive)
    #expect(!header(.paused, awakeSince: nil, rows: rows([.working])).isLive)
}
