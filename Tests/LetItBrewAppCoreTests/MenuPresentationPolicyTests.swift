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

@Test func sessionRowsAndRepositorySummaryUseAllFourCatalogNames() throws {
    let now = Date(timeIntervalSince1970: 10_000)
    let ids = ["claude", "codex", "opencode", "copilot"]
    let rows = MenuSessionPresentationPolicy.rows(from: ids.enumerated().map { index, id in
        input(id: id, tool: id, repositoryPath: "/work/all", updatedAt: now.addingTimeInterval(TimeInterval(-index)))
    }, now: now)
    #expect(rows.map(\.toolName) == ["Claude Code", "Codex", "OpenCode", "GitHub Copilot CLI"])
    let summary = try #require(MenuRepositoryPresentationPolicy.groups(from: rows).first?.summaryText)
    #expect(summary == "1 Claude Code · 1 Codex · 1 OpenCode · 1 GitHub Copilot CLI")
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

@Test func groupCountsSeparateWorkingFromWaiting() throws {
    let now = Date(timeIntervalSince1970: 10_000)
    let mixed = try #require(group(repositoryPath: "/work/app", sessions: [
        input(id: "a", updatedAt: now),
        input(id: "b", state: .waitingForAnswer, updatedAt: now),
        input(id: "c", state: .waitingForApproval, updatedAt: now),
    ], now: now))
    #expect(mixed.sessionCountText == "1 working · 2 waiting")

    let waitingOnly = try #require(group(repositoryPath: "/work/app", sessions: [
        input(id: "a", state: .waitingForAnswer, updatedAt: now),
        input(id: "b", state: .waitingForApproval, updatedAt: now),
    ], now: now))
    #expect(waitingOnly.sessionCountText == "2 waiting")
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
        let group = try #require(MenuRepositoryPresentationPolicy.groups(from: rows).first)

        #expect(row.toolID == expectedToolID)
        #expect(row.toolName == "Unknown agent")
        #expect(group.summaryText == "1 Unknown agent")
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

@Test func repositoryGroupsUseAgentMixWorkingCountAndCollisionSafeShortIDs() throws {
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
    #expect(group.summaryText == "1 Claude Code · 2 Codex")
    #expect(group.sessionCountText == "3 working")
    #expect(group.sessions.map(\.shortID) == ["5279876d", "94eea3c2", "a211c7f4"])
}

@Test func repositoryGroupUsesSingularWorkingCopyAndOrdersUnknownAgentsAlphabetically() throws {
    let now = Date(timeIntervalSince1970: 10_000)
    let single = try #require(group(
        repositoryPath: "/work/single",
        sessions: [input(id: "single", repositoryPath: "/work/single", updatedAt: now)],
        now: now
    ))
    let mixed = try #require(group(
        repositoryPath: "/work/mixed",
        sessions: [
            input(id: "codex", tool: "codex", repositoryPath: "/work/mixed", updatedAt: now),
            input(id: "claude", tool: "claude", repositoryPath: "/work/mixed", updatedAt: now.addingTimeInterval(-1)),
            input(id: "zeta", tool: "zeta", repositoryPath: "/work/mixed", updatedAt: now.addingTimeInterval(-2)),
            input(id: "alpha", tool: "alpha", repositoryPath: "/work/mixed", updatedAt: now.addingTimeInterval(-3)),
        ],
        now: now
    ))

    #expect(single.sessionCountText == "1 working")
    #expect(mixed.summaryText == "1 Claude Code · 1 Codex · 1 Alpha · 1 Zeta")
}

@Test func repositoryGroupsUseFullPathsSortByNewestActivityAndExtendShortIDCollisions() {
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
    #expect(groups[0].sessions.map(\.shortID) == ["abcdef12-o", "abcdef12-t"])
    #expect(groups[0].summaryText == "1 Claude Code · 1 Codex")
}

@Test func repositoryLayoutUsesFlatRowsForOneSessionAndExpandedChildrenForManySessions() throws {
    let now = Date(timeIntervalSince1970: 10_000)
    let persistent = input(
        id: "5279876d-persistent", repositoryPath: "/work/letitbrew", updatedAt: now
    )
    let added = input(
        id: "94eea3c2-added", tool: "claude", repositoryPath: "/work/letitbrew",
        updatedAt: now.addingTimeInterval(-1)
    )
    let singleGroup = try #require(MenuRepositoryPresentationPolicy.groups(
        from: MenuSessionPresentationPolicy.rows(from: [persistent], now: now)
    ).first)
    let multiGroup = try #require(MenuRepositoryPresentationPolicy.groups(
        from: MenuSessionPresentationPolicy.rows(from: [persistent, added], now: now)
    ).first)

    let single = MenuRepositoryLayoutPolicy.items(for: singleGroup, isExpanded: false)
    let collapsed = MenuRepositoryLayoutPolicy.items(for: multiGroup, isExpanded: false)
    let expanded = MenuRepositoryLayoutPolicy.items(for: multiGroup, isExpanded: true)

    #expect(single.map(\.id) == [.session("5279876d-persistent")])
    #expect(single[0].shortSessionID == nil)
    #expect(collapsed.map(\.id) == [.header("/work/letitbrew")])
    #expect(expanded.map(\.id) == [
        .header("/work/letitbrew"),
        .session("5279876d-persistent"),
        .session("94eea3c2-added"),
    ])
    #expect(expanded[1].shortSessionID == "5279876d")
}

@Test func groupedSessionTitleUsesTheFolderInsteadOfAnInternalID() throws {
    let now = Date(timeIntervalSince1970: 10_000)
    let rows = MenuSessionPresentationPolicy.rows(from: [
        input(
            id: "v1|8:opencode|session-one", tool: "opencode", project: "sandbox",
            repositoryPath: "/Users/me/Documents/Github.nosync/sandbox", updatedAt: now
        ),
        input(
            id: "another-session", tool: "codex", project: "sandbox",
            repositoryPath: "/Users/me/Documents/Github.nosync/sandbox",
            updatedAt: now.addingTimeInterval(-1)
        ),
    ], now: now)
    let group = try #require(MenuRepositoryPresentationPolicy.groups(from: rows).first)
    let expanded = MenuRepositoryLayoutPolicy.items(for: group, isExpanded: true)

    #expect(expanded[1].groupedProject == "sandbox")
    #expect(expanded[1].shortSessionID == "v1|8:ope")
}

@Test func repositoryLayoutItemIDsStayStableWhenActiveTimeChanges() throws {
    let now = Date(timeIntervalSince1970: 10_000)
    let original = try #require(group(
        repositoryPath: "/work/stable",
        sessions: [
            input(id: "stable-a", repositoryPath: "/work/stable", activeWorkingTime: 60, updatedAt: now),
            input(id: "stable-b", repositoryPath: "/work/stable", activeWorkingTime: 120, updatedAt: now.addingTimeInterval(-1)),
        ],
        now: now
    ))
    let refreshed = try #require(group(
        repositoryPath: "/work/stable",
        sessions: [
            input(id: "stable-a", repositoryPath: "/work/stable", activeWorkingTime: 600, updatedAt: now),
            input(id: "stable-b", repositoryPath: "/work/stable", activeWorkingTime: 720, updatedAt: now.addingTimeInterval(-1)),
        ],
        now: now
    ))

    #expect(MenuRepositoryLayoutPolicy.items(for: original, isExpanded: true).map(\.id)
        == MenuRepositoryLayoutPolicy.items(for: refreshed, isExpanded: true).map(\.id))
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

@Test func expandedRepositoryKeepsItsHeaderAndSelectionWhenOneSessionRemains() throws {
    let now = Date(timeIntervalSince1970: 10_000)
    let single = try #require(group(repositoryPath: "/work/app", sessions: [
        input(id: "survivor", updatedAt: now),
    ], now: now))
    let state = MenuRepositoryExpansionPolicy.updatedState(
        current: .init(expandedRepositoryID: single.id, initialized: true),
        hasLoadedSnapshot: true, groups: [single]
    )
    let items = MenuRepositoryLayoutPolicy.items(
        for: single, isExpanded: state.expandedRepositoryID == single.id
    )

    #expect(state.expandedRepositoryID == "/work/app")
    #expect(items.map(\.id) == [.header("/work/app"), .session("survivor")])
    #expect(MenuActivityViewportMetrics.height(for: items) == 72)
    #expect(MenuRepositoryExpansionPolicy.reconcile(current: single.id, groups: []) == nil)
}

@Test func repositoryExpansionKeepsOnlyTheSelectedMultiSessionGroupExpanded() throws {
    let now = Date(timeIntervalSince1970: 10_000)
    let older = try #require(group(
        repositoryPath: "/work/older",
        sessions: [
            input(id: "older-a", repositoryPath: "/work/older", updatedAt: now.addingTimeInterval(-2)),
            input(id: "older-b", repositoryPath: "/work/older", updatedAt: now.addingTimeInterval(-3)),
        ],
        now: now
    ))
    let newest = try #require(group(
        repositoryPath: "/work/newest",
        sessions: [
            input(id: "newest-a", repositoryPath: "/work/newest", updatedAt: now),
            input(id: "newest-b", repositoryPath: "/work/newest", updatedAt: now.addingTimeInterval(-1)),
        ],
        now: now
    ))

    #expect(MenuRepositoryExpansionPolicy.initialExpandedID(in: [newest, older]) == newest.id)
    #expect(MenuRepositoryExpansionPolicy.toggle(current: older.id, requested: newest.id) == newest.id)
    #expect(MenuRepositoryExpansionPolicy.toggle(current: newest.id, requested: newest.id) == nil)
    #expect(MenuRepositoryExpansionPolicy.reconcile(current: newest.id, groups: [older]) == nil)
}

@Test func repositoryExpansionWaitsForTheFirstLoadedSnapshot() throws {
    let now = Date(timeIntervalSince1970: 10_000)
    let newest = try #require(group(
        repositoryPath: "/work/newest",
        sessions: [
            input(id: "newest-a", repositoryPath: "/work/newest", updatedAt: now),
            input(id: "newest-b", repositoryPath: "/work/newest", updatedAt: now.addingTimeInterval(-1)),
        ],
        now: now
    ))

    let unloaded = MenuRepositoryExpansionPolicy.updatedState(
        current: MenuRepositoryExpansionState(
            expandedRepositoryID: nil,
            initialized: false
        ),
        hasLoadedSnapshot: false,
        groups: []
    )
    #expect(unloaded == MenuRepositoryExpansionState(
        expandedRepositoryID: nil,
        initialized: false
    ))

    let loaded = MenuRepositoryExpansionPolicy.updatedState(
        current: unloaded,
        hasLoadedSnapshot: true,
        groups: [newest]
    )
    #expect(loaded == MenuRepositoryExpansionState(
        expandedRepositoryID: "/work/newest",
        initialized: true
    ))
}

@Test func repositoryExpansionTreatsLoadedZeroAsInitializationWithoutOpeningLater() throws {
    let now = Date(timeIntervalSince1970: 10_000)
    let later = try #require(group(
        repositoryPath: "/work/later",
        sessions: [
            input(id: "later-a", repositoryPath: "/work/later", updatedAt: now),
            input(id: "later-b", repositoryPath: "/work/later", updatedAt: now.addingTimeInterval(-1)),
        ],
        now: now
    ))

    let loadedZero = MenuRepositoryExpansionPolicy.updatedState(
        current: MenuRepositoryExpansionState(
            expandedRepositoryID: nil,
            initialized: false
        ),
        hasLoadedSnapshot: true,
        groups: []
    )
    #expect(loadedZero == MenuRepositoryExpansionState(
        expandedRepositoryID: nil,
        initialized: true
    ))

    let laterMultiSessionGroup = MenuRepositoryExpansionPolicy.updatedState(
        current: loadedZero,
        hasLoadedSnapshot: true,
        groups: [later]
    )
    #expect(laterMultiSessionGroup == MenuRepositoryExpansionState(
        expandedRepositoryID: nil,
        initialized: true
    ))
}

@Test func activityViewportFitsItsRowsUntilTheCap() throws {
    let now = Date(timeIntervalSince1970: 10_000)
    let headerPlusFourRows = try #require(group(
        repositoryPath: "/work/four",
        sessions: (1...4).map {
            input(id: "four-\($0)", repositoryPath: "/work/four", updatedAt: now.addingTimeInterval(TimeInterval(-$0)))
        },
        now: now
    ))
    let headerPlusTwelveRows = try #require(group(
        repositoryPath: "/work/twelve",
        sessions: (1...12).map {
            input(id: "twelve-\($0)", repositoryPath: "/work/twelve", updatedAt: now.addingTimeInterval(TimeInterval(-$0)))
        },
        now: now
    ))
    let singleSession = try #require(group(
        repositoryPath: "/work/single",
        sessions: [input(id: "single", repositoryPath: "/work/single", updatedAt: now)],
        now: now
    ))

    #expect(MenuActivityViewportMetrics.height(for: MenuRepositoryLayoutPolicy.items(
        for: headerPlusFourRows,
        isExpanded: true
    )) == 198)
    #expect(MenuActivityViewportMetrics.height(for: MenuRepositoryLayoutPolicy.items(
        for: headerPlusTwelveRows,
        isExpanded: true
    )) == MenuActivityViewportMetrics.maximumHeight)
    #expect(MenuActivityViewportMetrics.height(for: MenuRepositoryLayoutPolicy.items(
        for: singleSession,
        isExpanded: false
    )) == 50)
}

@Test func waitingSessionsComeFirstUnderTheirOwnSection() throws {
    let now = Date(timeIntervalSince1970: 10_000)
    let rows = MenuSessionPresentationPolicy.rows(from: [
        input(id: "a", repositoryPath: "/work/app", updatedAt: now),
        input(id: "b", repositoryPath: "/work/app", updatedAt: now.addingTimeInterval(-1)),
        input(id: "c", repositoryPath: "/work/app", state: .waitingForApproval, updatedAt: now.addingTimeInterval(-2)),
        input(id: "d", project: "site", repositoryPath: "/work/site", updatedAt: now.addingTimeInterval(-3)),
    ], now: now)
    let groups = MenuRepositoryPresentationPolicy.groups(from: rows.filter { !$0.isWaiting })
    let items = MenuBoardLayoutPolicy.items(
        waiting: rows.filter(\.isWaiting),
        groups: groups,
        expandedRepositoryID: "/work/app"
    )

    #expect(items.map(\.id) == [
        .section(.needsYou),
        .session("c"),
        .section(.working),
        .header("/work/app"),
        .session("a"),
        .session("b"),
        .session("d"),
    ])
    #expect(items[1].isGroupedSession == false)
    #expect(items[4].isGroupedSession)
    #expect(items[1].shortSessionID == "c")
    #expect(items[6].shortSessionID == nil)
    #expect(groups.first?.sessionCountText == "2 working")
    #expect(MenuActivityViewportMetrics.height(for: items) == 222)
}

@Test func aSessionOnItsOwnRowKeepsItsShortIDWhenItsFolderHasAWait() {
    let now = Date(timeIntervalSince1970: 10_000)
    let rows = MenuSessionPresentationPolicy.rows(from: [
        input(id: "5279876d-working", updatedAt: now),
        input(id: "94eea3c2-waiting", state: .waitingForAnswer, updatedAt: now.addingTimeInterval(-1)),
    ], now: now)
    let items = MenuBoardLayoutPolicy.items(
        waiting: rows.filter(\.isWaiting),
        groups: MenuRepositoryPresentationPolicy.groups(from: rows.filter { !$0.isWaiting }),
        expandedRepositoryID: nil
    )

    #expect(items.map(\.id) == [
        .section(.needsYou),
        .session("94eea3c2-waiting"),
        .section(.working),
        .session("5279876d-working"),
    ])
    #expect(items[1].shortSessionID == "94eea3c2")
    #expect(items[3].shortSessionID == "5279876d")
    #expect(items[3].isGroupedSession == false)
}

@Test func boardHasNoSectionsWithoutAWait() throws {
    let now = Date(timeIntervalSince1970: 10_000)
    let rows = MenuSessionPresentationPolicy.rows(from: [
        input(id: "a", updatedAt: now),
    ], now: now)
    let items = MenuBoardLayoutPolicy.items(
        waiting: [],
        groups: MenuRepositoryPresentationPolicy.groups(from: rows),
        expandedRepositoryID: nil
    )
    #expect(items.map(\.id) == [.session("a")])

    let waitingOnly = MenuSessionPresentationPolicy.rows(from: [
        input(id: "w", state: .waitingForAnswer, updatedAt: now),
    ], now: now)
    #expect(MenuBoardLayoutPolicy.items(
        waiting: waitingOnly,
        groups: [],
        expandedRepositoryID: nil
    ).map(\.id) == [.section(.needsYou), .session("w")])
}

@Test func monitoringSessionsReadAsMonitoringAndStopCountingWhenTheirLeaseEnds() throws {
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
    let group = try #require(MenuRepositoryPresentationPolicy.groups(from: rows).first)
    #expect(group.sessionCountText == "1 working · 1 monitoring · 1 not reporting")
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

private func group(
    repositoryPath: String,
    sessions: [SessionMenuInput],
    now: Date
) -> MenuRepositoryPresentation? {
    MenuRepositoryPresentationPolicy.groups(
        from: MenuSessionPresentationPolicy.rows(from: sessions, now: now)
    ).first { $0.id == repositoryPath }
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

@Test func notchBoardDropsSectionGapsAndSpacesItsCardsWithinTheCap() {
    let now = Date(timeIntervalSince1970: 10_000)
    let rows = MenuSessionPresentationPolicy.rows(from: [
        input(id: "a", repositoryPath: "/work/app", updatedAt: now),
        input(id: "b", repositoryPath: "/work/app", updatedAt: now.addingTimeInterval(-1)),
        input(id: "c", repositoryPath: "/work/app", state: .waitingForApproval, updatedAt: now.addingTimeInterval(-2)),
        input(id: "d", project: "site", repositoryPath: "/work/site", updatedAt: now.addingTimeInterval(-3)),
    ], now: now)
    let board = MenuBoardLayoutPolicy.items(
        waiting: rows.filter(\.isWaiting),
        groups: MenuRepositoryPresentationPolicy.groups(from: rows.filter { !$0.isWaiting }),
        expandedRepositoryID: "/work/app"
    )

    let menu = MenuBoardSurfacePolicy.items(board, on: .menu)
    #expect(menu == board)
    #expect(menu.indices.map { MenuBoardSurfacePolicy.gap(before: $0, in: menu, on: .menu) }.allSatisfy { $0 == 0 })
    #expect(MenuBoardSurfacePolicy.height(for: menu, on: .menu) == 222)

    let notch = MenuBoardSurfacePolicy.items(board, on: .notch)
    #expect(notch.map(\.id) == [.session("c"), .header("/work/app"), .session("a"), .session("b"), .session("d")])
    #expect(notch.indices.map { MenuBoardSurfacePolicy.gap(before: $0, in: notch, on: .notch) } == [0, 6, 0, 0, 6])
    #expect(MenuBoardSurfacePolicy.height(for: notch, on: .notch) == 226)
}

@Test func notchBoardGapsStillRespectTheViewportCap() {
    let now = Date(timeIntervalSince1970: 10_000)
    let rows = MenuSessionPresentationPolicy.rows(from: (0..<8).map {
        input(id: "s\($0)", project: "p\($0)", repositoryPath: "/work/p\($0)", updatedAt: now.addingTimeInterval(-Double($0)))
    }, now: now)
    let board = MenuBoardLayoutPolicy.items(
        waiting: [],
        groups: MenuRepositoryPresentationPolicy.groups(from: rows),
        expandedRepositoryID: nil
    )

    #expect(MenuBoardSurfacePolicy.height(for: board, on: .notch) == MenuActivityViewportMetrics.maximumHeight)
}

@Test func menuDividersSeparateOnlyNeighbouringFlatRows() {
    let now = Date(timeIntervalSince1970: 10_000)
    let rows = MenuSessionPresentationPolicy.rows(from: [
        input(id: "waiting-1", project: "api", repositoryPath: "/work/api", state: .waitingForApproval, updatedAt: now),
        input(id: "waiting-2", project: "docs", repositoryPath: "/work/docs", state: .waitingForAnswer, updatedAt: now.addingTimeInterval(-1)),
        input(id: "flat-1", project: "site", repositoryPath: "/work/site", updatedAt: now.addingTimeInterval(-2)),
        input(id: "flat-2", project: "tools", repositoryPath: "/work/tools", updatedAt: now.addingTimeInterval(-3)),
        input(id: "nested-1", repositoryPath: "/work/app", updatedAt: now.addingTimeInterval(-4)),
        input(id: "nested-2", repositoryPath: "/work/app", updatedAt: now.addingTimeInterval(-5)),
    ], now: now)
    let board = MenuBoardLayoutPolicy.items(
        waiting: rows.filter(\.isWaiting),
        groups: MenuRepositoryPresentationPolicy.groups(from: rows.filter { !$0.isWaiting }),
        holds: MenuHoldPresentationPolicy.rows(from: [
            HoldRecord(pid: 7, label: "make", startedAt: now),
            HoldRecord(pid: 8, label: "npm test", startedAt: now),
        ], now: now),
        expandedRepositoryID: "/work/app"
    )

    func divided(on surface: MenuSurface) -> [MenuRepositoryLayoutItem.ID] {
        board.indices.filter { MenuBoardSurfacePolicy.showsDivider(before: $0, in: board, on: surface) }.map { board[$0].id }
    }
    #expect(divided(on: .menu) == [.session("flat-2"), .hold(8)])
    #expect(divided(on: .notch).isEmpty)
}

@Test func menuWaitingCardsKeepASmallGapBetweenThem() {
    let now = Date(timeIntervalSince1970: 10_000)
    let rows = MenuSessionPresentationPolicy.rows(from: [
        input(id: "waiting-1", project: "api", repositoryPath: "/work/api", state: .waitingForApproval, updatedAt: now),
        input(id: "waiting-2", project: "docs", repositoryPath: "/work/docs", state: .waitingForAnswer, updatedAt: now.addingTimeInterval(-1)),
        input(id: "flat-1", project: "site", repositoryPath: "/work/site", updatedAt: now.addingTimeInterval(-2)),
        input(id: "flat-2", project: "tools", repositoryPath: "/work/tools", updatedAt: now.addingTimeInterval(-3)),
    ], now: now)
    let board = MenuBoardLayoutPolicy.items(
        waiting: rows.filter(\.isWaiting),
        groups: MenuRepositoryPresentationPolicy.groups(from: rows.filter { !$0.isWaiting }),
        expandedRepositoryID: nil
    )

    #expect(board.indices.map { MenuBoardSurfacePolicy.gap(before: $0, in: board, on: .menu) } == [0, 0, 4, 0, 0, 0])
    #expect(MenuBoardSurfacePolicy.height(for: board, on: .menu) == 212)
}
