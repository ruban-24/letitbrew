import Foundation
import Testing
@testable import LetItBrewAppCore
import LetItBrewCore

private let now = Date(timeIntervalSince1970: 100_000)

private func input(
    _ id: String,
    tool: String = "codex",
    folder: String = "/work/app",
    state: MenuSessionState = .working,
    minutes: Double = 5,
    age: TimeInterval = 0,
    waitingFor: TimeInterval? = nil
) -> SessionMenuInput {
    SessionMenuInput(
        id: id, tool: tool, project: folder.split(separator: "/").last.map(String.init) ?? "",
        repositoryPath: folder, state: state, activeWorkingTime: minutes * 60,
        updatedAt: now.addingTimeInterval(-age),
        waitingSince: waitingFor.map { now.addingTimeInterval(-$0) }
    )
}

private func board(
    _ inputs: [SessionMenuInput],
    holds: [HoldRecord] = [],
    order: [String] = []
) -> [MenuRepositoryLayoutItem] {
    let rows = MenuSessionPresentationPolicy.rows(from: inputs, now: now, previousIDs: order)
    return MenuBoardLayoutPolicy.items(
        waiting: rows.filter(\.isWaiting),
        groups: MenuRepositoryPresentationPolicy.groups(from: rows.filter { !$0.isWaiting }),
        idle: MenuSessionPresentationPolicy.idleRows(from: inputs, now: now, previousIDs: order),
        holds: MenuHoldPresentationPolicy.rows(from: holds, now: now),
        order: order
    )
}

private func folders(_ items: [MenuRepositoryLayoutItem]) -> [MenuRepositoryPresentation] {
    items.compactMap { if case .folder(let folder) = $0 { folder } else { nil } }
}

@Test func onlyTheWaitingSessionMovesToNeedsYou() throws {
    let items = board([
        input("a-c462", folder: "/work/snoozy", minutes: 41),
        input("a-7d20", tool: "gemini", folder: "/work/snoozy", minutes: 12, age: 1),
        input("a-3e5a", tool: "claude", folder: "/work/snoozy", state: .monitoring, minutes: 63, age: 2),
        input("a-2db1", tool: "claude", folder: "/work/snoozy", state: .waitingForApproval, age: 3),
        input("a-7f3a", folder: "/work/website", minutes: 18, age: 4),
    ])

    #expect(items.map(\.id) == [
        .section(.needsYou), .waiting("a-2db1"),
        .section(.working), .folder("/work/snoozy"), .folder("/work/website"),
    ])
    let snoozy = try #require(folders(items).first)
    #expect(snoozy.project == "snoozy")
    #expect(snoozy.sessions.map(\.shortID) == ["c462", "7d20", "3e5a"])
}

@Test(arguments: [MenuSessionState.waitingForApproval, .waitingForAnswer])
func aFolderWhereEveryoneWaitsHasNoRow(state: MenuSessionState) {
    let items = board([input("one", state: state), input("two", state: state, age: 1)])

    #expect(items.map(\.id) == [.section(.needsYou), .waiting("one"), .waiting("two")])
}

@Test func workingHasItsHeadingWithoutAWaitAndForHoldsAlone() {
    let hold = HoldRecord(pid: 100, label: "make", startedAt: now)

    #expect(board([input("one")]).map(\.id) == [.section(.working), .folder("/work/app")])
    #expect(board([], holds: [hold]).map(\.id) == [.section(.working), .hold(100)])
    #expect(board([input("one")], holds: [hold]).map(\.id)
        == [.section(.working), .folder("/work/app"), .hold(100)])
    #expect(board([]).isEmpty)
}

@Test func foldersWithTheSameNameButDifferentPathsStayApart() {
    let items = board([input("one", folder: "/a/app"), input("two", folder: "/b/app", age: 1)])

    #expect(items.map(\.id) == [.section(.working), .folder("/a/app"), .folder("/b/app")])
}

@Test func quietFoldersFollowTheWorkingOnesAndTheHolds() {
    let items = board([
        input("idle", folder: "/work/notes", state: .idle),
        input("ended", folder: "/work/docs", state: .leaseEnded, age: 10),
        input("busy", folder: "/work/app", age: 20),
    ], holds: [HoldRecord(pid: 100, label: "make", startedAt: now)])

    #expect(items.map(\.id) == [
        .section(.working), .folder("/work/app"), .hold(100), .folder("/work/notes"), .folder("/work/docs"),
    ])
    #expect(folders(items).map(\.isQuiet) == [false, true, true])
}

@Test func quietFoldersKeepTheirOrderWhenOneOfThemIsUpdated() {
    let inputs = [
        input("work", folder: "/work/a"),
        input("first", folder: "/work/b", state: .idle, age: 60),
        input("second", folder: "/work/c", state: .idle, age: 5),
    ]

    #expect(folders(board(inputs, order: ["work", "first", "second"])).map(\.id) == ["/work/a", "/work/b", "/work/c"])
    #expect(folders(board(inputs)).map(\.id) == ["/work/a", "/work/c", "/work/b"])
}

@Test func anIdleSessionStaysInAFolderThatIsStillWorking() {
    let items = board([
        input("idle", state: .idle),
        input("busy", age: 5),
    ])

    #expect(items.map(\.id) == [.section(.working), .folder("/work/app")])
    #expect(folders(items).first?.sessions.map(\.id) == ["idle", "busy"])
    #expect(folders(items).first?.isQuiet == false)
}

@Test func idleSessionsAloneLeaveTheBoardEmpty() {
    #expect(board([input("idle", state: .idle)]).isEmpty)
    #expect(board([input("idle", state: .idle)], holds: [HoldRecord(pid: 100, label: "make", startedAt: now)])
        .map(\.id) == [.section(.working), .hold(100)])
}

@Test func anIdleSessionWhoseAgentHasExitedIsNotShown() {
    let inputs = [4_001, 4_002].map { (pid: Int32) in
        SessionMenuInput(
            id: "s\(pid)", tool: "codex", project: "app", repositoryPath: "/work/app", state: .idle,
            activeWorkingTime: 60, updatedAt: now, agentPID: pid
        )
    } + [input("unknown", state: .idle)]

    #expect(MenuSessionPresentationPolicy.idleRows(from: inputs, now: now, isAlive: { $0 == 4_001 }).map(\.id)
        == ["s4001", "unknown"])
}

@Test func aSessionKeepsItsPlaceInTheFolderWhenItGoesQuietOrWaits() {
    let items = board([
        input("first", state: .idle, age: 60),
        input("second", state: .waitingForAnswer, age: 30),
        input("third"),
        input("new", age: -5),
    ], order: ["first", "second", "third"])

    #expect(folders(items).first?.sessions.map(\.id) == ["first", "third", "new"])
}

@Test func shortIDsAreSharedOutAcrossWaitingWorkingAndIdleSessions() {
    let items = board([
        input("a-7f3a", state: .waitingForApproval),
        input("b-7f3a", age: 1),
        input("c-7f3a", state: .idle, age: 2),
    ])
    var ids: [String] = folders(items).flatMap(\.sessions).map(\.shortID)
    for case .waiting(let session) in items { ids.append(session.shortID) }

    #expect(Set(ids).count == 3)
    #expect(ids.last == "7f3a")
}

@Test func onlySessionsWithTheSameFolderAgentAndTimeAreTied() throws {
    let items = board([
        input("a-7f3a", folder: "/work/website", minutes: 18.2),
        input("a-c5b0", folder: "/work/website", minutes: 18.9, age: 1),
        input("a-1111", tool: "claude", folder: "/work/website", minutes: 18, age: 2),
        input("a-2222", folder: "/work/website", minutes: 4, age: 3),
        input("a-3333", folder: "/work/blender", minutes: 18, age: 4),
    ])

    #expect(folders(items).map { SessionTiePolicy.tiedIDs(in: $0.sessions.map(\.session)) }
        == [["a-7f3a", "a-c5b0"], []])
}

@Test func monitoringAndQuietSessionsCountForATieButAWaitDoesNot() {
    let rows = MenuSessionPresentationPolicy.rows(from: [
        input("working"), input("monitoring", state: .monitoring), input("ended", state: .leaseEnded),
        input("waiting", state: .waitingForAnswer),
    ], now: now) + MenuSessionPresentationPolicy.idleRows(from: [input("idle", state: .idle)], now: now)

    #expect(SessionTiePolicy.tiedIDs(in: rows) == ["working", "monitoring", "ended", "idle"])
}
