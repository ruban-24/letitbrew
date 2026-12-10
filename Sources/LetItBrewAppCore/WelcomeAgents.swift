import Foundation
import LetItBrewCore

public enum WelcomeAgents {
    public static func detected(
        targets: [AgentID: URL],
        directoryExists: (URL) -> Bool
    ) -> [AgentID] {
        AgentID.allCases.filter { agent in
            guard let target = targets[agent] else { return false }
            return directoryExists(ownFolder(of: agent, target: target))
        }
    }

    public static func listed(detected: [AgentID], connected: Set<String>) -> [AgentID] {
        AgentID.allCases.filter { detected.contains($0) || connected.contains($0.rawValue) }
    }

    public static func toConnect(
        listed: [AgentID],
        checked: Set<String>,
        alreadyConnected: Set<String>
    ) -> [String] {
        listed.map(\.rawValue).filter {
            checked.contains($0) && !alreadyConnected.contains($0)
        }
    }

    private static func ownFolder(of agent: AgentID, target: URL) -> URL {
        let folder = target.deletingLastPathComponent()
        switch agent {
        case .copilot, .opencode, .pi:
            return folder.deletingLastPathComponent()
        case .claude, .codex, .cursor, .gemini, .qwen, .kimi:
            return folder
        }
    }
}
