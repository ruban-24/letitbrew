import LetItBrewCore

public struct AgentShelfItem: Equatable, Identifiable, Sendable {
    public enum State: Equatable, Sendable {
        case available
        case selected
        case connected
        case notFound
        case disconnected
        case checking
        case needsAttention(String)
    }

    public enum Mark: Equatable, Sendable {
        case ring
        case tick
        case lock
    }

    public let agent: AgentID
    public let state: State
    public let isOutlined: Bool
    public let isEnabled: Bool
    public let recoveryDetail: String?

    public var id: AgentID { agent }

    public var status: String {
        switch state {
        case .available: "Available"
        case .selected: "Selected"
        case .connected: "Connected"
        case .notFound: "Not found"
        case .disconnected: "Connect"
        case .checking: "Checking…"
        case .needsAttention(let status): status
        }
    }

    public var mark: Mark? {
        switch state {
        case .available: .ring
        case .selected: .tick
        case .connected: .lock
        case .notFound, .disconnected, .checking, .needsAttention: nil
        }
    }

    public var help: String {
        switch state {
        case .available, .selected, .notFound:
            ""
        case .connected, .disconnected, .checking, .needsAttention:
            isEnabled
                ? recoveryDetail ?? "\(isOutlined ? "Disconnect" : "Connect") \(agent.displayName)"
                : ""
        }
    }

    public var spokenStatus: String {
        recoveryDetail ?? (state == .disconnected ? "Not watched" : status)
    }

    public var needsAttention: Bool {
        if case .needsAttention = state { true } else { false }
    }
}

extension AgentShelfItem {
    public static func watching(
        _ agent: AgentID,
        isWatched: Bool,
        state: AgentConnectionState,
        disposition: AgentConnectionDisposition,
        details: [String]
    ) -> AgentShelfItem {
        let needsRecovery = disposition == .disconnectFailed
            || (isWatched && AgentSetupAttentionPolicy.needsAttention(state: state, disposition: disposition))
        let shelfState: State = if needsRecovery {
            .needsAttention(isWatched ? state.rawValue : "Couldn’t disconnect")
        } else if !isWatched {
            .disconnected
        } else {
            switch state {
            case .connecting: .checking
            case .connected: .connected
            case .actionNeeded, .couldNotConnect: .needsAttention(state.rawValue)
            }
        }
        return AgentShelfItem(
            agent: agent,
            state: shelfState,
            isOutlined: isWatched,
            isEnabled: true,
            recoveryDetail: needsRecovery ? details.first : nil
        )
    }
}

extension WelcomeAgentGrid {
    public var shelf: [AgentShelfItem] {
        tiles.map { tile in
            let state: AgentShelfItem.State = if tile.isConnected {
                .connected
            } else if !tile.isFound {
                .notFound
            } else {
                tile.isSelected ? .selected : .available
            }
            return AgentShelfItem(
                agent: tile.agent,
                state: state,
                isOutlined: state == .selected,
                isEnabled: state == .selected || state == .available,
                recoveryDetail: nil
            )
        }
    }
}
