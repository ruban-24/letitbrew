import Foundation

public struct NotchClosedLidStatus: Equatable, Sendable {
    public enum Tone: Equatable, Sendable {
        case ready
        case setup
        case attention
        case off
    }

    public let text: String
    public let tone: Tone

    public static func resolve(
        closedLidEnabled: Bool,
        recoveryState: DaemonRecoveryState,
        reconnectPending: Bool
    ) -> NotchClosedLidStatus {
        guard closedLidEnabled else { return NotchClosedLidStatus(text: "Closed lid off", tone: .off) }
        if ClosedLidSetupAttentionPolicy.needsAttention(
            closedLidEnabled: closedLidEnabled,
            recoveryState: recoveryState,
            reconnectPending: reconnectPending
        ) {
            return ClosedLidSetupAttentionPolicy.needsRepair(recoveryState: recoveryState)
                ? NotchClosedLidStatus(text: "Closed lid needs attention", tone: .attention)
                : NotchClosedLidStatus(text: "Closed lid not set up", tone: .setup)
        }
        return recoveryState == .ready
            ? NotchClosedLidStatus(text: "Closed lid ready", tone: .ready)
            : NotchClosedLidStatus(text: "Checking closed lid…", tone: .off)
    }
}

public struct NotchPeekTrigger: Sendable {
    private struct Wait: Hashable, Sendable {
        let id: String
        let since: Date?
    }

    private var seen: Set<Wait>?

    public init() {}

    public mutating func observe(
        _ rows: [MenuSessionPresentation],
        snapshotLoaded: Bool
    ) -> [MenuSessionPresentation] {
        guard snapshotLoaded else { return [] }
        let waiting = rows.filter(\.isWaiting)
        let current = Set(waiting.map { Wait(id: $0.id, since: $0.waitingSince) })
        let ids = Set(rows.map(\.id))
        let previous = seen
        seen = (previous ?? []).union(current).filter { ids.contains($0.id) }
        guard let previous else { return [] }
        return waiting.filter { !previous.contains(Wait(id: $0.id, since: $0.waitingSince)) }
    }
}

public struct NotchPeekPresentation: Equatable, Sendable {
    public let sessionID: String
    public let toolID: String
    public let title: String
    public let detail: String
    public let agentPID: Int32?

    public init(sessionID: String, toolID: String, title: String, detail: String, agentPID: Int32?) {
        self.sessionID = sessionID
        self.toolID = toolID
        self.title = title
        self.detail = detail
        self.agentPID = agentPID
    }

    public init(_ row: MenuSessionPresentation) {
        let wait = row.state == .waitingForApproval ? "Waiting for your approval" : "Waiting for your answer"
        self.init(
            sessionID: row.id,
            toolID: row.toolID,
            title: "\(row.toolName) needs you",
            detail: "\(row.project) · \(wait)",
            agentPID: row.agentPID
        )
    }

    public static func next(
        newlyWaiting: [MenuSessionPresentation],
        livesInNotch: Bool,
        panelIsOpen: Bool
    ) -> NotchPeekPresentation? {
        guard livesInNotch, !panelIsOpen, let first = newlyWaiting.first else { return nil }
        return NotchPeekPresentation(first)
    }
}
