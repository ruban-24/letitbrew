import Testing
import Foundation
@testable import LetItBrewCore

private func record(
    _ id: String,
    tool: String = "claude",
    pid: Int32? = nil,
    ageSeconds: TimeInterval,
    now: Date
) -> SessionRecord {
    SessionRecord(
        id: id, tool: tool, state: .working, detail: nil, cwd: "/tmp/\(id)",
        pid: pid, updatedAt: now.addingTimeInterval(-ageSeconds)
    )
}

@Test func recentSessionsUseOnlyHookAgeAndIgnoreLegacyPID() {
    let now = Date(timeIntervalSince1970: 1_000)
    let live = record("v1|6:claude|4:live|0:", pid: 999_999, ageSeconds: 10, now: now)
    let stale = record("v1|6:claude|5:stale|0:", ageSeconds: 43_201, now: now)

    #expect(SessionStore.recent(
        records: [stale, live], now: now, ttl: 43_200
    ).map(\.id) == ["v1|6:claude|4:live|0:"])
}

@Test func recentUsesAStrictNonnegativeAgeWindow() {
    let now = Date(timeIntervalSince1970: 1_000)
    let ttl: TimeInterval = 60
    let cases: [(String, TimeInterval, Bool)] = [
        ("zero", 0, true),
        ("exact-ttl", ttl, false),
        ("future", -1, false),
    ]

    for (name, age, expected) in cases {
        let session = record("v1|6:claude|\(name.utf8.count):\(name)|0:",
                             ageSeconds: age, now: now)
        #expect(
            SessionStore.recent(records: [session], now: now, ttl: ttl).isEmpty == !expected,
            Comment(rawValue: name)
        )
    }
}

@Test func recentRejectsNonpositiveAndNonfiniteTTLs() {
    let now = Date(timeIntervalSince1970: 1_000)
    let session = record("v1|6:claude|4:live|0:", ageSeconds: 0, now: now)

    for ttl: TimeInterval in [0, -1, .nan, .infinity, -.infinity] {
        #expect(SessionStore.recent(records: [session], now: now, ttl: ttl).isEmpty)
    }
}

@Test func preV06BareIDsRemainDecodableButCannotDriveActivity() throws {
    let data = Data(#"{"id":"legacy","tool":"claude","state":"working","detail":null,"cwd":"/tmp","pid":null,"updatedAt":1000}"#.utf8)
    let legacy = try JSONDecoder().decode(SessionRecord.self, from: data)

    #expect(legacy.id == "legacy")
    #expect(SessionStore.recent(
        records: [legacy], now: Date(timeIntervalSince1970: 1_001), ttl: 43_200
    ).isEmpty)
}

@Test func recentRejectsMalformedOrMismatchedHookRecordIDs() {
    let now = Date(timeIntervalSince1970: 1_000)
    let invalidIDs = [
        "v1|6:claude|4:live|",
        "v1|6:claude|5:live|0:",
        "v1|6:claude|4:live|0:extra",
        "v1|7:unknown|4:live|0:",
        "v1|6:claude|0:|0:",
        "legacy",
    ]
    let records = invalidIDs.map { record($0, ageSeconds: 10, now: now) }
        + [record("v1|5:codex|4:live|0:", tool: "claude", ageSeconds: 10, now: now)]

    #expect(SessionStore.recent(records: records, now: now, ttl: 43_200).isEmpty)
}

@Test func recentSessionsSortByRecency() {
    let now = Date(timeIntervalSince1970: 1_000)
    let records = [
        record("v1|6:claude|3:old|0:", ageSeconds: 300, now: now),
        record("v1|6:claude|3:new|0:", ageSeconds: 5, now: now),
        record("v1|6:claude|3:mid|0:", ageSeconds: 60, now: now),
    ]

    #expect(SessionStore.recent(records: records, now: now, ttl: 43_200)
        .map(\.id) == ["v1|6:claude|3:new|0:", "v1|6:claude|3:mid|0:", "v1|6:claude|3:old|0:"])
}

@Test func killZeroRejectsNonPositivePids() {
    let liveness = KillZeroLiveness()
    #expect(liveness.isAlive(pid: 0) == false)
    #expect(liveness.isAlive(pid: -1) == false)
}

@Test func killZeroReportsTheCurrentProcessAlive() {
    #expect(KillZeroLiveness().isAlive(pid: getpid()) == true)
}

@Test func killZeroReportsAReapedChildDead() throws {
    let task = Process()
    task.executableURL = URL(fileURLWithPath: "/usr/bin/true")
    try task.run()
    let pid = task.processIdentifier
    task.waitUntilExit()
    #expect(KillZeroLiveness().isAlive(pid: pid) == false)
}

@Test func killZeroReportsAnotherUsersProcessAlive() {
    #expect(KillZeroLiveness().isAlive(pid: 1) == true)
}

private func exitedAgentRecord(_ state: SessionState, pid: Int32?) -> SessionRecord {
    SessionRecord(id: "v1|6:claude|\(UUID().uuidString.utf8.count):\(UUID().uuidString)|0:",
                  tool: "claude", state: state, detail: nil, cwd: "/tmp/repo", pid: pid,
                  updatedAt: Date())
}

@Test func exitedAgentsAreDroppedOnlyWhenInTurnWithAKnownDeadPID() throws {
    let task = Process()
    task.executableURL = URL(fileURLWithPath: "/usr/bin/true")
    try task.run()
    let dead = task.processIdentifier
    task.waitUntilExit()

    let deadWorking = exitedAgentRecord(.working, pid: dead)
    let deadWaiting = exitedAgentRecord(.waiting, pid: dead)
    let deadIdle = exitedAgentRecord(.idle, pid: dead)
    let noPID = exitedAgentRecord(.working, pid: nil)
    let alive = exitedAgentRecord(.working, pid: getpid())
    let otherUser = exitedAgentRecord(.working, pid: 1)

    let kept = SessionStore.excludingExitedAgents(
        [deadWorking, deadWaiting, deadIdle, noPID, alive, otherUser]
    )
    #expect(kept.map(\.id) == [deadIdle, noPID, alive, otherUser].map(\.id))
}

@Test func exitedAgentExclusionUsesTheInjectedLivenessOnlyForInTurnRecords() {
    var asked: [Int32] = []
    let kept = SessionStore.excludingExitedAgents(
        [exitedAgentRecord(.working, pid: 7), exitedAgentRecord(.idle, pid: 8),
         exitedAgentRecord(.waiting, pid: nil)]
    ) { pid in
        asked.append(pid)
        return false
    }
    #expect(asked == [7])
    #expect(kept.count == 2)
}
