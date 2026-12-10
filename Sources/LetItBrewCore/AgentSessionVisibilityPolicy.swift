import Foundation

public enum AgentSessionVisibilityPolicy {
    public static func visibleSessions(
        from sessions: [SessionRecord],
        connectedAgentIDs: Set<String>
    ) -> [SessionRecord] {
        let normalizedIDs = Set(connectedAgentIDs.map { $0.lowercased() })
        return sessions.filter { normalizedIDs.contains($0.tool.lowercased()) }
    }
}
