import Darwin
import Foundation

public struct KillZeroLiveness: Sendable {
    public init() {}

    public func isAlive(pid: Int32) -> Bool {
        guard pid > 0 else { return false }
        if kill(pid, 0) == 0 { return true }
        return errno == EPERM
    }
}

public enum SessionStore {
    public static func recent(
        records: [SessionRecord],
        now: Date,
        ttl: TimeInterval
    ) -> [SessionRecord] {
        guard ttl.isFinite, ttl > 0 else { return [] }
        return records
            .filter { record in
                guard let parsed = HookRecordID(encoded: record.id),
                      parsed.agent.rawValue == record.tool
                else { return false }
                let age = now.timeIntervalSince(record.updatedAt)
                return age >= 0 && age < ttl
            }
            .sorted { $0.updatedAt > $1.updatedAt }
    }

    public static func excludingExitedAgents(
        _ records: [SessionRecord],
        isAlive: (Int32) -> Bool = { KillZeroLiveness().isAlive(pid: $0) }
    ) -> [SessionRecord] {
        records.filter { record in
            guard record.state.isInTurn, let pid = record.pid else { return true }
            return isAlive(pid)
        }
    }
}
