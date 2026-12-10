import Foundation

public struct Settings: Equatable, Sendable {
    public var batteryFloor: Int = 20
    public var onlyWhileConnectedToPower = false
    public var respectLowPowerMode = false
    public var allowDisplaysToSleep = true
    public var lidClosedFollowsSession: Bool = true
    public var staleTTL: TimeInterval = 12 * 3_600
    public var workingSilenceThreshold: TimeInterval = 120
    public var monitoringHoldLimit: TimeInterval = 7_200

    public init() {}
}

public struct PowerState: Equatable, Sendable {
    public var onBattery: Bool
    public var batteryPercent: Int
    public var thermal: ProcessInfo.ThermalState
    public var lowPowerModeEnabled: Bool
    public var trusted: Bool

    public init(
        onBattery: Bool,
        batteryPercent: Int,
        thermal: ProcessInfo.ThermalState,
        lowPowerModeEnabled: Bool = false,
        trusted: Bool = true
    ) {
        self.onBattery = onBattery
        self.batteryPercent = batteryPercent
        self.thermal = thermal
        self.lowPowerModeEnabled = lowPowerModeEnabled
        self.trusted = trusted
    }
}

public struct Decision: Equatable, Sendable {
    public var holdSystem: Bool
    public var holdLidClosed: Bool
    public var holdDisplay: Bool
    public var reason: String
    public var wantedBy: HoldDemandCount
    public var releasedBy: PowerRule?

    public init(
        holdSystem: Bool,
        holdLidClosed: Bool,
        holdDisplay: Bool = false,
        reason: String,
        wantedBy: HoldDemandCount = HoldDemandCount(),
        releasedBy: PowerRule? = nil
    ) {
        self.holdSystem = holdSystem
        self.holdLidClosed = holdLidClosed
        self.holdDisplay = holdDisplay
        self.reason = reason
        self.wantedBy = wantedBy
        self.releasedBy = releasedBy
    }
}

public enum PowerRule: Equatable, Sendable {
    case unknownBattery
    case connectedPowerOnly
    case batteryFloor(Int)
    case lowPowerMode
    case thermal
}

public struct HoldDemandCount: Equatable, Sendable {
    public var agents: Int
    public var holds: Int
    public var manualSessions: Int

    public init(agents: Int = 0, holds: Int = 0, manualSessions: Int = 0) {
        self.agents = agents
        self.holds = holds
        self.manualSessions = manualSessions
    }

    public var isEmpty: Bool { agents == 0 && holds == 0 && manualSessions == 0 }

    var reason: String {
        var parts: [String] = []
        if agents > 0 { parts.append("\(agents) working") }
        if manualSessions > 0 { parts.append("manual session") }
        if holds > 0 { parts.append(holds == 1 ? "1 hold" : "\(holds) holds") }
        return parts.joined(separator: ", ")
    }
}

public struct RunningApprovals: Equatable, Sendable {
    public static let answerLeadTolerance: TimeInterval = 3
    public static let copilotAnswerLeadTolerance: TimeInterval = 1
    public static let minimumRunTime: TimeInterval = 2

    public static let none = RunningApprovals()

    private var running: Set<String> = []

    public init() {}

    public static func answerIsSilent(_ session: SessionRecord) -> Bool {
        session.state == .waiting && session.detail == SessionWaitDetail.approval
            && [AgentID.claude, .copilot, .gemini, .qwen]
                .contains { $0.rawValue == session.tool }
    }

    public static func agentsToRead(_ sessions: [SessionRecord]) -> Set<Int32> {
        Set(sessions.filter(answerIsSilent).compactMap(\.pid))
    }

    public static func observing(
        _ sessions: [SessionRecord],
        children: [AgentChildProcess],
        now: Date
    ) -> RunningApprovals {
        var result = RunningApprovals()
        for wait in sessions.filter(answerIsSilent) {
            guard let agent = wait.pid else { continue }
            let earliest = earliestStart(for: wait)
            let latest = now.addingTimeInterval(-minimumRunTime)
            if children.contains(where: {
                $0.parentPID == agent && $0.processGroup == $0.pid
                    && $0.startedAt >= earliest && $0.startedAt <= latest
            }) {
                result.running.insert(key(wait))
            }
        }
        return result
    }

    public func isRunning(_ session: SessionRecord) -> Bool {
        Self.answerIsSilent(session) && running.contains(Self.key(session))
    }

    public func holdsAwake(_ session: SessionRecord) -> Bool {
        switch session.state {
        case .working: true
        case .idle: false
        case .waiting: isRunning(session)
        }
    }

    private static func earliestStart(for wait: SessionRecord) -> Date {
        let lead = wait.tool == AgentID.claude.rawValue
            ? answerLeadTolerance : copilotAnswerLeadTolerance
        return waitStart(wait).addingTimeInterval(-lead)
    }

    private static func waitStart(_ wait: SessionRecord) -> Date {
        if let observed = wait.eventObservedAt,
           let changed = wait.stateChangedAt,
           observed.rounded(.down) == changed.timeIntervalSince1970.rounded(.down) {
            return Date(timeIntervalSince1970: observed)
        }
        return wait.stateChangedAt ?? wait.updatedAt
    }

    private static func key(_ session: SessionRecord) -> String {
        let since = (session.stateChangedAt ?? session.updatedAt).timeIntervalSince1970
        return "\(session.id)\u{1F}\(session.stateTransitionID ?? "")\u{1F}\(since)"
    }
}

public func decide(
    sessions: [SessionRecord],
    demands: [KeepAwakeDemand] = [],
    now: Date,
    settings: Settings,
    power: PowerState,
    runningApprovals: RunningApprovals = .none,
    lowPowerModeOwnedByLetItBrew: Bool = false
) -> Decision {
    let familyEdges = MonitoringLease.latestEdges(sessions)
    let expiredLeases = sessions.filter {
        MonitoringLease.expired(
            $0, familyEdges: familyEdges, now: now, limit: settings.monitoringHoldLimit
        )
    }
    let wanted = HoldDemandCount(
        agents: sessions.count {
            runningApprovals.holdsAwake($0) && !expiredLeases.contains($0)
        },
        holds: demands.count { if case .hold = $0 { true } else { false } },
        manualSessions: demands.count {
            if case .manualSession(let deadline) = $0 { deadline.map { $0 > now } ?? true } else { false }
        }
    )
    func release(_ reason: String, _ rule: PowerRule) -> Decision {
        Decision(holdSystem: false, holdLidClosed: false, reason: reason, wantedBy: wanted,
                 releasedBy: rule)
    }

    if !power.trusted {
        return release("battery state unknown", .unknownBattery)
    }

    if settings.onlyWhileConnectedToPower, power.onBattery {
        return release("battery power", .connectedPowerOnly)
    }

    if power.onBattery, power.batteryPercent <= settings.batteryFloor {
        return release("battery \(power.batteryPercent)%", .batteryFloor(settings.batteryFloor))
    }

    if settings.respectLowPowerMode, power.lowPowerModeEnabled,
       !lowPowerModeOwnedByLetItBrew {
        return release("low power mode", .lowPowerMode)
    }

    if power.thermal == .serious || power.thermal == .critical {
        return release("thermal pressure", .thermal)
    }

    if !wanted.isEmpty {
        return Decision(
            holdSystem: true,
            holdLidClosed: settings.lidClosedFollowsSession,
            holdDisplay: !settings.allowDisplaysToSleep,
            reason: wanted.reason,
            wantedBy: wanted
        )
    }

    guard !sessions.isEmpty else {
        return Decision(holdSystem: false, holdLidClosed: false, reason: "no agent sessions")
    }
    if sessions.contains(where: { $0.state == .waiting }) {
        return Decision(holdSystem: false, holdLidClosed: false, reason: "agents waiting for you")
    }
    if !expiredLeases.isEmpty {
        return Decision(holdSystem: false, holdLidClosed: false,
                        reason: "monitoring hold expired")
    }
    return Decision(holdSystem: false, holdLidClosed: false, reason: "all agents idle")
}

public enum MonitoringLease {
    public static func applies(to record: SessionRecord) -> Bool {
        guard record.state == .working else { return false }
        return HookSessionUpdater.isWaitingOnBackgroundWork(record)
            || HookRecordID(encoded: record.id)?.childID != nil
    }

    public static func familyID(of record: SessionRecord) -> String {
        guard let id = HookRecordID(encoded: record.id),
              let parent = HookRecordID(agent: id.agent, parentID: id.parentID)
        else { return record.id }
        return parent.encoded
    }

    public static func latestEdges(_ records: [SessionRecord]) -> [String: Date] {
        records.reduce(into: [:]) { edges, record in
            let family = familyID(of: record)
            var edge = record.updatedAt
            if let familyEdge = record.familyEdgeAt {
                edge = max(edge, Date(timeIntervalSince1970: familyEdge))
            }
            edges[family] = max(edges[family] ?? edge, edge)
        }
    }

    public static func expired(
        _ record: SessionRecord,
        familyEdges: [String: Date],
        now: Date,
        limit: TimeInterval
    ) -> Bool {
        guard applies(to: record), limit.isFinite, limit > 0 else { return false }
        let edge = max(familyEdges[familyID(of: record)] ?? record.updatedAt, record.updatedAt)
        return now.timeIntervalSince(edge) >= limit
    }
}
