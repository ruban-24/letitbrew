import Foundation
import Testing
@testable import LetItBrewAppCore
import LetItBrewCore

@Test func headerCopyPrioritizesPausedThenAwakeThenSafetyRelease() {
    #expect(MenuHeaderCopy.resolve(isPaused: true, isKeepingAwake: true)
        == "Snoozy is paused")
    #expect(MenuHeaderCopy.resolve(isPaused: false, isKeepingAwake: true)
        == "Keeping your Mac awake")
    #expect(MenuHeaderCopy.resolve(
        isPaused: true,
        isKeepingAwake: false,
        releaseConstraint: .battery(percent: 20)
    ) == "Snoozy is paused")
    #expect(MenuHeaderCopy.resolve(
        isPaused: false,
        isKeepingAwake: true,
        releaseConstraint: .thermal
    ) == "Keeping your Mac awake")
    #expect(MenuHeaderCopy.resolve(
        isPaused: false,
        isKeepingAwake: false,
        releaseConstraint: .battery(percent: 20)
    ) == "Battery limit reached")
    #expect(MenuHeaderCopy.resolve(
        isPaused: false,
        isKeepingAwake: false,
        releaseConstraint: .connectedPowerOnly
    ) == "Running on battery")
    #expect(MenuHeaderCopy.resolve(
        isPaused: false,
        isKeepingAwake: false,
        releaseConstraint: .lowPowerMode
    ) == "Low Power Mode is on")
    #expect(MenuHeaderCopy.resolve(
        isPaused: false,
        isKeepingAwake: false,
        releaseConstraint: .thermal
    ) == "Mac is too warm")
    #expect(MenuHeaderCopy.resolve(
        isPaused: false,
        isKeepingAwake: false,
        releaseConstraint: .powerUnavailable
    ) == "Power status unavailable")
    #expect(MenuHeaderCopy.resolve(isPaused: false, isKeepingAwake: false)
        == "Watching for agents")
}

@Test func headerDetailDescribesOnlyWorkingRows() {
    let now = Date(timeIntervalSince1970: 10_000)
    let rows = MenuSessionPresentationPolicy.rows(from: [
        input(id: "working", state: .working, updatedAt: now),
        input(id: "idle", state: .idle, updatedAt: now.addingTimeInterval(-1)),
    ], now: now)

    #expect(MenuHeaderDetailCopy.resolve(context: .awake, rows: rows)
        == "1 agent is working")
    #expect(MenuHeaderDetailCopy.resolve(context: .idle, rows: rows)
        == "Your Mac can sleep normally")
    #expect(MenuHeaderDetailCopy.resolve(context: .paused, rows: rows)
        == "Agents will not keep your Mac awake")
    #expect(MenuHeaderDetailCopy.resolve(context: .paused, rows: [])
        == "Agents will not keep your Mac awake")
}

@Test func batteryRowIsConditionalAndProtectionAware() {
    let battery = PowerState(onBattery: true, batteryPercent: 68, thermal: .nominal)
    #expect(MenuBatteryPresentationPolicy.resolve(
        power: battery,
        batteryFloor: 20,
        releaseConstraint: nil
    )?.text == "Battery 68% · Sleep hold stops below 20%")

    let plugged = PowerState(onBattery: false, batteryPercent: 100, thermal: .nominal)
    #expect(MenuBatteryPresentationPolicy.resolve(
        power: plugged,
        batteryFloor: 20,
        releaseConstraint: nil
    ) == nil)

    #expect(MenuBatteryPresentationPolicy.resolve(
        power: plugged,
        batteryFloor: 20,
        releaseConstraint: .lowPowerMode
    )?.text == "Low Power Mode released the sleep hold")

    #expect(MenuBatteryPresentationPolicy.resolve(
        power: battery,
        batteryFloor: 20,
        releaseConstraint: .battery(percent: 20)
    )?.isAttention == true)
}

@Test func batteryIconUsesTheNearestNativeSteppedLevel() {
    #expect(MenuBatteryIconPolicy.systemImageName(percent: 0) == "battery.0percent")
    #expect(MenuBatteryIconPolicy.systemImageName(percent: 12) == "battery.0percent")
    #expect(MenuBatteryIconPolicy.systemImageName(percent: 13) == "battery.25percent")
    #expect(MenuBatteryIconPolicy.systemImageName(percent: 24) == "battery.25percent")
    #expect(MenuBatteryIconPolicy.systemImageName(percent: 25) == "battery.25percent")
    #expect(MenuBatteryIconPolicy.systemImageName(percent: 37) == "battery.25percent")
    #expect(MenuBatteryIconPolicy.systemImageName(percent: 38) == "battery.50percent")
    #expect(MenuBatteryIconPolicy.systemImageName(percent: 50) == "battery.50percent")
    #expect(MenuBatteryIconPolicy.systemImageName(percent: 62) == "battery.50percent")
    #expect(MenuBatteryIconPolicy.systemImageName(percent: 63) == "battery.75percent")
    #expect(MenuBatteryIconPolicy.systemImageName(percent: 75) == "battery.75percent")
    #expect(MenuBatteryIconPolicy.systemImageName(percent: 87) == "battery.75percent")
    #expect(MenuBatteryIconPolicy.systemImageName(percent: 88) == "battery.100percent")
    #expect(MenuBatteryIconPolicy.systemImageName(percent: 99) == "battery.100percent")
    #expect(MenuBatteryIconPolicy.systemImageName(percent: 100) == "battery.100percent")
}

@Test func supplementaryRowsKeepReleaseFailureBeforeUpdate() throws {
    let version = try #require(StableUpdateVersion("0.6.6"))

    #expect(MenuSupplementaryRowPolicy.rows(
        holdReleaseFailure: "Release failed",
        availableVersion: version
    ) == [
        .holdReleaseFailure("Release failed"),
        .update(version),
    ])
}

@Test func popupConnectionAttentionAppearsOnlyAtZeroConnectedAgents() {
    #expect(MenuSetupAttentionPolicy.presentation(for: MenuSetupAttentionInput(
        hasUpdateResult: false,
        closedLidNeedsAttention: false,
        connectedAgentCount: 0
    )) == MenuSetupAttentionPresentation(
        title: "Connect an agent",
        detail: "Connect your agent in Settings",
        actionTitle: "Connect",
        tone: .setup
    ))

    #expect(MenuSetupAttentionPolicy.presentation(for: MenuSetupAttentionInput(
        hasUpdateResult: false,
        closedLidNeedsAttention: false,
        connectedAgentCount: 1
    )) == nil)
}

@Test func updateAndClosedLidWarningsRemainIndependent() {
    #expect(MenuSetupAttentionPolicy.presentation(for: MenuSetupAttentionInput(
        hasUpdateResult: true,
        closedLidNeedsAttention: true,
        connectedAgentCount: 0
    ))?.title == "Review update result")
    #expect(MenuSetupAttentionPolicy.presentation(for: MenuSetupAttentionInput(
        hasUpdateResult: false,
        closedLidNeedsAttention: true,
        connectedAgentCount: 0
    ))?.title == "Closed lid isn’t on yet")
}

@Test func onlyAClosedLidProblemIsAnAttentionRow() {
    func row(
        update: Bool,
        closedLid: Bool,
        repair: Bool = false,
        agents: Int
    ) -> MenuSetupAttentionPresentation? {
        MenuSetupAttentionPolicy.presentation(for: MenuSetupAttentionInput(
            hasUpdateResult: update,
            closedLidNeedsAttention: closedLid,
            closedLidNeedsRepair: repair,
            connectedAgentCount: agents
        ))
    }

    #expect(row(update: false, closedLid: true, agents: 1)?.tone == .setup)
    #expect(row(update: false, closedLid: true, agents: 1)?.actionTitle == "Set up")
    #expect(row(update: false, closedLid: true, repair: true, agents: 1)?.tone == .attention)
    #expect(row(update: true, closedLid: true, agents: 1)?.tone == .setup)
    #expect(row(update: true, closedLid: true, agents: 1)?.actionTitle == "Review")
    #expect(row(update: true, closedLid: true, agents: 1)?.detail == "See what changed")
    #expect(row(update: false, closedLid: false, agents: 0)?.tone == .setup)
}

@Test func headerCopyMatchesEnabledIdleAndPausedStates() {
    #expect(MenuHeaderCopy.resolve(
        isPaused: false,
        isKeepingAwake: false
    ) == "Watching for agents")
    #expect(MenuHeaderDetailCopy.resolve(
        context: .idle,
        rows: []
    ) == "Your Mac can sleep normally")
    #expect(MenuHeaderDetailCopy.resolve(
        context: .paused,
        rows: []
    ) == "Agents will not keep your Mac awake")
}

@Test func sessionRowsUseAllFourCatalogNames() {
    let now = Date(timeIntervalSince1970: 10_000)
    let ids = ["claude", "codex", "opencode", "copilot"]
    let rows = MenuSessionPresentationPolicy.rows(from: ids.enumerated().map { index, id in
        input(id: id, tool: id, repositoryPath: "/work/all", updatedAt: now.addingTimeInterval(TimeInterval(-index)))
    }, now: now)
    #expect(rows.map(\.toolName) == ["Claude Code", "Codex", "OpenCode", "GitHub Copilot CLI"])
}

@Test func sessionRowsKeepWorkingAndWaitingInputs() {
    let now = Date(timeIntervalSince1970: 10_000)
    let cases: [(SessionMenuInput, [String], String?, Bool)] = [
        (input(id: "working", state: .working, updatedAt: now), ["working"], "Working", false),
        (input(id: "answer", state: .waitingForAnswer, updatedAt: now), ["answer"],
         "Waiting for your answer", true),
        (input(id: "approval", state: .waitingForApproval, updatedAt: now), ["approval"],
         "Needs your approval", true),
        (input(id: "idle", state: .idle, updatedAt: now), [], nil, false),
    ]

    for (session, expectedIDs, expectedText, expectedWaiting) in cases {
        let rows = MenuSessionPresentationPolicy.rows(from: [session], now: now)
        #expect(rows.map(\.id) == expectedIDs)
        #expect(rows.first?.stateText == expectedText)
        #expect(rows.first?.accessibilityState == expectedText)
        #expect(rows.allSatisfy { $0.isWaiting == expectedWaiting })
    }
}

@Test func aSessionKeepsItsRowWhileItWaitsAndResumes() {
    let now = Date(timeIntervalSince1970: 10_000)
    let first = MenuSessionPresentationPolicy.rows(from: [
        input(id: "a", updatedAt: now.addingTimeInterval(-2)),
        input(id: "b", updatedAt: now.addingTimeInterval(-1)),
    ], now: now)
    #expect(first.map(\.id) == ["b", "a"])

    let waiting = MenuSessionPresentationPolicy.rows(from: [
        input(id: "a", updatedAt: now.addingTimeInterval(-2)),
        input(id: "b", state: .waitingForApproval, updatedAt: now),
    ], now: now, previousIDs: first.map(\.id))
    #expect(waiting.map(\.id) == ["b", "a"])
}

@Test func rowsCarryTheAgentProcessForBringingItsAppForward() {
    let now = Date(timeIntervalSince1970: 10_000)
    let rows = MenuSessionPresentationPolicy.rows(from: [
        SessionMenuInput(
            id: "pid", tool: "claude", project: "app", repositoryPath: "/work/app",
            state: .working, activeWorkingTime: 1, updatedAt: now, agentPID: 812
        ),
        input(id: "unknown", updatedAt: now),
    ], now: now)
    #expect(rows.map(\.agentPID) == [812, nil])
}

@Test func menuStateShowsAWaitWithARunningApprovedCommandAsWorking() {
    let since = Date(timeIntervalSince1970: 1_000)
    let now = since.addingTimeInterval(30)
    var record = SessionRecord(
        id: "wait", tool: "claude", state: .waiting, detail: SessionWaitDetail.approval,
        cwd: "/work/app", pid: 7, updatedAt: since
    )
    record.stateChangedAt = since
    let command = AgentChildProcess(
        pid: 70, parentPID: 7, processGroup: 70, startedAt: since.addingTimeInterval(5)
    )
    func resolve(_ children: [AgentChildProcess]) -> MenuSessionState {
        MenuSessionState.resolve(
            record, runningApprovals: .observing([record], children: children, now: now)
        )
    }
    #expect(resolve([]) == .waitingForApproval)
    #expect(resolve([command]) == .working)

    record.detail = SessionWaitDetail.question
    #expect(resolve([]) == .waitingForAnswer)
    #expect(resolve([command]) == .waitingForAnswer)
    record.detail = nil
    #expect(resolve([]) == .waitingForAnswer)

    record.state = .idle
    #expect(resolve([command]) == .idle)
}

@Test func sessionRowsKeepBlankToolIdentityWhileDisplayingUnknownAgent() throws {
    let now = Date(timeIntervalSince1970: 10_000)
    let cases = [("", ""), (" \n\t ", " \n\t ")]

    for (tool, expectedToolID) in cases {
        let rows = MenuSessionPresentationPolicy.rows(from: [
            input(id: "unknown", tool: tool, repositoryPath: "/work/unknown", updatedAt: now)
        ], now: now)
        let row = try #require(rows.first)

        #expect(row.toolID == expectedToolID)
        #expect(row.toolName == "Unknown agent")
    }
}

@Test func sessionRowsSortByUpdatedTimeThenSessionIDAndKeepDurationFormatting() {
    let now = Date(timeIntervalSince1970: 10_000)
    let rows = MenuSessionPresentationPolicy.rows(from: [
        input(id: "z-last", activeWorkingTime: 3_725, updatedAt: now.addingTimeInterval(-1)),
        input(id: "a-first", activeWorkingTime: 60, updatedAt: now),
        input(id: "b-second", activeWorkingTime: 95, updatedAt: now),
    ], now: now)

    #expect(rows.map(\.id) == ["a-first", "b-second", "z-last"])
    #expect(rows.map(\.activeTimeText) == ["1m", "1m", "1h 2m"])
    #expect(rows.map(\.stateText) == ["Working", "Working", "Working"])
}

@Test func activeTimeUsesTheAccumulatedWorkingDuration() {
    let now = Date(timeIntervalSince1970: 10_000)
    let row = MenuSessionPresentationPolicy.rows(from: [
        input(id: "session", activeWorkingTime: 7_320, updatedAt: now)
    ], now: now).first

    #expect(row?.activeTimeText == "2h 2m")
}

@Test func activeTimeOfADayOrMoreShowsOnlyWholeDays() {
    let now = Date(timeIntervalSince1970: 10_000)
    let rows = MenuSessionPresentationPolicy.rows(from: [
        input(id: "a", activeWorkingTime: 23 * 3_600 + 59 * 60, updatedAt: now),
        input(id: "b", activeWorkingTime: 24 * 3_600, updatedAt: now.addingTimeInterval(-1)),
        input(id: "c", activeWorkingTime: 22 * 86_400 + 16 * 3_600, updatedAt: now.addingTimeInterval(-2)),
    ], now: now)

    #expect(rows.map(\.activeTimeText) == ["23h 59m", "1d", "22d"])
}

@Test func olderRefreshCannotReplaceANewerPresentedSnapshot() {
    let newer = Date(timeIntervalSince1970: 10_000)
    let older = newer.addingTimeInterval(-1)

    #expect(!MenuSnapshotOrderPolicy.shouldApply(
        candidateObservedAt: older,
        latestAppliedAt: newer
    ))
}

@Test func menuSnapshotIncludesHooksWrittenDuringReadWithoutAcceptingFutureRecords() {
    let start = Date(timeIntervalSince1970: 1_000.999)
    var clock = start
    let snapshot = MenuSessionSnapshot.read(loadRecords: {
        clock = Date(timeIntervalSince1970: 1_001.001)
        return [
            SessionRecord(id: "v1|6:claude|4:live|0:", tool: "claude", state: .working,
                          detail: nil, cwd: "/work/app", pid: nil,
                          updatedAt: Date(timeIntervalSince1970: 1_001)),
            SessionRecord(id: "v1|6:claude|6:future|0:", tool: "claude", state: .working,
                          detail: nil, cwd: "/work/app", pid: nil,
                          updatedAt: Date(timeIntervalSince1970: 1_002)),
        ]
    }, now: { clock }, ttl: 43_200)

    #expect(snapshot.sessions.map(\.id) == ["v1|6:claude|4:live|0:"])
    #expect(snapshot.readStartedAt == start)
    #expect(snapshot.now == Date(timeIntervalSince1970: 1_001.001))
    #expect(!MenuSnapshotOrderPolicy.shouldApply(
        candidateObservedAt: snapshot.readStartedAt,
        latestAppliedAt: Date(timeIntervalSince1970: 1_001)
    ))
}

@Test func repositoryGroupsNameTheirFolderAndGiveEachSessionAShortID() throws {
    let now = Date(timeIntervalSince1970: 10_000)
    let rows = MenuSessionPresentationPolicy.rows(from: [
        input(id: "5279876d-6100", tool: "codex", project: "letitbrew",
              repositoryPath: "/Users/me/code/letitbrew", updatedAt: now),
        input(id: "94eea3c2-9000", tool: "claude", project: "letitbrew",
              repositoryPath: "/Users/me/code/letitbrew", updatedAt: now.addingTimeInterval(-1)),
        input(id: "a211c7f4-2200", tool: "codex", project: "letitbrew",
              repositoryPath: "/Users/me/code/letitbrew", updatedAt: now.addingTimeInterval(-2)),
    ], now: now)

    let group = try #require(MenuRepositoryPresentationPolicy.groups(from: rows).first)

    #expect(group.id == "/Users/me/code/letitbrew")
    #expect(group.project == "letitbrew")
    #expect(group.sessions.map(\.shortID) == ["6100", "9000", "2200"])
}

@Test func repositoryGroupsUseFullPathsAndSortByNewestActivity() {
    let now = Date(timeIntervalSince1970: 10_000)
    let rows = MenuSessionPresentationPolicy.rows(from: [
        input(id: "abcdef12-one", tool: "codex", project: "app",
              repositoryPath: "/work/one/app", updatedAt: now),
        input(id: "abcdef12-two", tool: "claude", project: "app",
              repositoryPath: "/work/one/app", updatedAt: now.addingTimeInterval(-1)),
        input(id: "separate", tool: "codex", project: "app",
              repositoryPath: "/work/two/app", updatedAt: now.addingTimeInterval(-2)),
        input(id: "same-time", tool: "other", project: "app",
              repositoryPath: "/work/three/app", updatedAt: now.addingTimeInterval(-2)),
    ], now: now)

    let groups = MenuRepositoryPresentationPolicy.groups(from: rows)

    #expect(groups.map(\.id) == ["/work/one/app", "/work/three/app", "/work/two/app"])
    #expect(groups[0].sessions.map(\.shortID) == ["2one", "2two"])
}

@Test func workingHookUpdatesKeepSessionAndRepositoryOrder() {
    let now = Date(timeIntervalSince1970: 10_000)
    let initial = MenuSessionPresentationPolicy.rows(from: [
        input(id: "a", repositoryPath: "/work/first", updatedAt: now),
        input(id: "b", repositoryPath: "/work/first", updatedAt: now.addingTimeInterval(-1)),
        input(id: "c", repositoryPath: "/work/second", updatedAt: now.addingTimeInterval(-2)),
    ], now: now)
    let initialGroups = MenuRepositoryPresentationPolicy.groups(from: initial)
    let refreshed = MenuSessionPresentationPolicy.rows(from: [
        input(id: "c", repositoryPath: "/work/second", updatedAt: now.addingTimeInterval(3)),
        input(id: "b", repositoryPath: "/work/first", activeWorkingTime: 120, updatedAt: now.addingTimeInterval(2)),
        input(id: "a", repositoryPath: "/work/first", updatedAt: now),
    ], now: now.addingTimeInterval(4), previousIDs: initial.map(\.id))
    let groups = MenuRepositoryPresentationPolicy.groups(
        from: refreshed, previousIDs: initialGroups.map(\.id)
    )

    #expect(refreshed.map(\.id) == ["a", "b", "c"])
    #expect(groups.map(\.id) == ["/work/first", "/work/second"])
    #expect(groups[0].sessions.map(\.id) == ["a", "b"])
    #expect(refreshed.first { $0.id == "b" }?.activeTimeText == "2m")
}

@Test func membershipChangesKeepSurvivorsInPlaceAndAppendNewSessionsAndRepositories() {
    let now = Date(timeIntervalSince1970: 10_000)
    let rows = MenuSessionPresentationPolicy.rows(from: [
        input(id: "b", repositoryPath: "/work/first", updatedAt: now),
        input(id: "c", repositoryPath: "/work/second", updatedAt: now.addingTimeInterval(3)),
        input(id: "new", repositoryPath: "/work/new", updatedAt: now.addingTimeInterval(4)),
        input(id: "a", repositoryPath: "/work/first", state: .idle, updatedAt: now.addingTimeInterval(5)),
    ], now: now.addingTimeInterval(6), previousIDs: ["a", "b", "c"])
    let groups = MenuRepositoryPresentationPolicy.groups(
        from: rows, previousIDs: ["/work/first", "/work/second"]
    )

    #expect(rows.map(\.id) == ["b", "c", "new"])
    #expect(groups.map(\.id) == ["/work/first", "/work/second", "/work/new"])
    #expect(groups[0].sessions.map(\.id) == ["b"])
}

@Test func monitoringSessionsReadAsMonitoringAndStopCountingWhenTheirLeaseEnds() {
    let now = Date(timeIntervalSince1970: 100_000)
    func record(
        id: String, detail: String?, updatedAt: Date, lastEvent: String = "Stop"
    ) -> SessionRecord {
        SessionRecord(
            id: id, tool: "claude", state: .working, detail: detail,
            cwd: "/work/app", pid: nil, updatedAt: updatedAt, lastEvent: lastEvent,
            startedAt: updatedAt, accumulatedWorkingTime: 60
        )
    }
    let approvals = RunningApprovals()
    let limit: TimeInterval = 7_200
    let fresh = record(id: "fresh", detail: SessionWorkDetail.backgroundShell, updatedAt: now.addingTimeInterval(-60))
    let crons = record(id: "crons", detail: SessionWorkDetail.scheduledTasks, updatedAt: now.addingTimeInterval(-60))
    let ended = record(id: "ended", detail: SessionWorkDetail.backgroundAgent, updatedAt: now.addingTimeInterval(-limit))
    let plain = record(
        id: "plain", detail: "running-command", updatedAt: now.addingTimeInterval(-limit),
        lastEvent: "PreToolUse"
    )

    #expect(MenuSessionState.resolve(fresh, runningApprovals: approvals, now: now, monitoringHoldLimit: limit)
        == .monitoring)
    #expect(MenuSessionState.resolve(crons, runningApprovals: approvals, now: now, monitoringHoldLimit: limit)
        == .monitoring)
    #expect(MenuSessionState.resolve(ended, runningApprovals: approvals, now: now, monitoringHoldLimit: limit)
        == .leaseEnded)
    #expect(MenuSessionState.resolve(plain, runningApprovals: approvals, now: now, monitoringHoldLimit: limit)
        == .working)
    let edges = MonitoringLease.latestEdges([ended]).mapValues { _ in now }
    #expect(MenuSessionState.resolve(
        ended, runningApprovals: approvals, now: now, familyEdges: edges, monitoringHoldLimit: limit
    ) == .monitoring)
    #expect(MenuSessionState.resolve(ended, runningApprovals: approvals) == .monitoring)

    let rows = MenuSessionPresentationPolicy.rows(from: [
        input(id: "fresh", state: .monitoring, updatedAt: now),
        input(id: "ended", state: .leaseEnded, updatedAt: now.addingTimeInterval(-1)),
        input(id: "plain", updatedAt: now.addingTimeInterval(-2)),
    ], now: now)
    #expect(rows.map(\.stateText) == [
        "Monitoring background tasks", "No update in 2 h · Mac can sleep", "Working",
    ])
    #expect(rows.map(\.isWorking) == [true, false, true])
    #expect(rows.map(\.isMonitoring) == [true, false, false])
    #expect(MenuHeaderDetailCopy.resolve(context: .awake, rows: rows)
        == "1 agent is working · 1 monitoring")
}

@Test func headerDetailNamesMonitoringWhenNothingElseWorks() {
    let now = Date(timeIntervalSince1970: 10_000)
    let one = MenuSessionPresentationPolicy.rows(from: [
        input(id: "a", state: .monitoring, updatedAt: now),
    ], now: now)
    #expect(MenuHeaderDetailCopy.resolve(context: .awake, rows: one)
        == "1 agent is monitoring background tasks")
    let two = MenuSessionPresentationPolicy.rows(from: [
        input(id: "a", state: .monitoring, updatedAt: now),
        input(id: "b", state: .monitoring, updatedAt: now.addingTimeInterval(-1)),
        input(id: "c", state: .waitingForAnswer, updatedAt: now.addingTimeInterval(-2)),
    ], now: now)
    #expect(MenuHeaderDetailCopy.resolve(context: .awake, rows: two)
        == "2 agents are monitoring background tasks · 1 waiting")
}

@Test func headerDetailCountsWaitingSessionsApart() {
    let now = Date(timeIntervalSince1970: 10_000)
    let rows = MenuSessionPresentationPolicy.rows(from: [
        input(id: "a", updatedAt: now),
        input(id: "b", updatedAt: now.addingTimeInterval(-1)),
        input(id: "c", state: .waitingForApproval, updatedAt: now.addingTimeInterval(-2)),
    ], now: now)
    #expect(MenuHeaderDetailCopy.resolve(context: .awake, rows: rows)
        == "2 agents are working · 1 waiting")
    #expect(MenuHeaderDetailCopy.resolve(context: .awake, rows: Array(rows.prefix(1)))
        == "1 agent is working")
}

private func input(
    id: String,
    tool: String = "codex",
    project: String = "app",
    repositoryPath: String = "/work/app",
    state: MenuSessionState = .working,
    activeWorkingTime: TimeInterval = 60,
    updatedAt: Date
) -> SessionMenuInput {
    SessionMenuInput(
        id: id,
        tool: tool,
        project: project,
        repositoryPath: repositoryPath,
        state: state,
        activeWorkingTime: activeWorkingTime,
        updatedAt: updatedAt
    )
}

@Test func headerSaysAgentsAreWaitingOnlyWhenNothingElseExplainsTheState() {
    #expect(MenuHeaderCopy.resolve(
        isPaused: false, isKeepingAwake: false, isWaitingForYou: true
    ) == "Agents are waiting for you")
    #expect(MenuHeaderCopy.resolve(
        isPaused: false, isKeepingAwake: true, isWaitingForYou: true
    ) == "Keeping your Mac awake")
    #expect(MenuHeaderCopy.resolve(
        isPaused: true, isKeepingAwake: false, isWaitingForYou: true
    ) == "Snoozy is paused")
    #expect(MenuHeaderCopy.resolve(
        isPaused: false, isKeepingAwake: false,
        releaseConstraint: .thermal, isWaitingForYou: true
    ) == "Mac is too warm")
}

@Test func aClosedLidServiceThatNeedsRepairSaysSoAndOpensClosedLid() {
    #expect(MenuSetupAttentionPolicy.presentation(for: MenuSetupAttentionInput(
        hasUpdateResult: false,
        closedLidNeedsAttention: true,
        closedLidNeedsRepair: true,
        connectedAgentCount: 1
    )) == MenuSetupAttentionPresentation(
        title: "Closed lid needs attention",
        detail: "Repair it in Settings",
        actionTitle: "Repair",
        tone: .attention,
        opensClosedLid: true
    ))
}

@Test func unfinishedClosedLidSetupAlsoOpensClosedLid() {
    #expect(MenuSetupAttentionPolicy.presentation(for: MenuSetupAttentionInput(
        hasUpdateResult: false,
        closedLidNeedsAttention: true,
        connectedAgentCount: 1
    )) == MenuSetupAttentionPresentation(
        title: "Closed lid isn’t on yet",
        detail: "One more step in Settings",
        actionTitle: "Set up",
        tone: .setup,
        opensClosedLid: true
    ))
}

@Test func closedLidWaitingForLoginItemsApprovalNeedsOneSwitch() {
    #expect(MenuSetupAttentionPolicy.presentation(for: MenuSetupAttentionInput(
        hasUpdateResult: false,
        closedLidNeedsAttention: true,
        closedLidAwaitsApproval: true,
        connectedAgentCount: 1
    )) == MenuSetupAttentionPresentation(
        title: "Closed lid isn’t on yet",
        detail: "One switch in System Settings",
        actionTitle: "Set up",
        tone: .setup,
        opensClosedLid: true
    ))
}

@Test(arguments: [
    (DaemonRecoveryState.approvalRequired(message: "Allow"), false),
    (.retryableFailure(.explicitSetupRequired(message: "Choose Set Up.")), false),
    (.retryableFailure(.handshakeFailed(message: "The closed-lid service is updating and cannot acquire a new hold.")), true),
    (.retryableFailure(.serviceStartFailed(message: "Launch failed")), true),
    (.retryableFailure(.upgradePreparationFailed(message: "restore debt remains")), true),
    (.ineligible(message: "Run Snoozy from Applications."), true),
])
func onlyUnfinishedSetupKeepsTheSetupWording(state: DaemonRecoveryState, needsRepair: Bool) {
    #expect(ClosedLidSetupAttentionPolicy.needsRepair(recoveryState: state) == needsRepair)
}

@Test func setupAttentionKnowsWhenClosedLidOnlyAwaitsApproval() {
    #expect(MenuSetupAttentionPolicy.awaitsApproval(.approvalRequired(message: "Turn on Snoozy in Login Items.")))
    #expect(!MenuSetupAttentionPolicy.awaitsApproval(.ready))
    #expect(!MenuSetupAttentionPolicy.awaitsApproval(.checking))
}

