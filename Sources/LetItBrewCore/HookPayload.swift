import Foundation

public struct HookPayload: Decodable, Equatable, Sendable {
    public enum BackgroundWork: Equatable, Sendable {
        case none
        case shellOnly
        case agent
    }

    public struct BackgroundTask: Equatable, Sendable {
        public var id: String?
        public var isShell: Bool
        public var mayBeWorking: Bool

        public init(id: String? = nil, isShell: Bool = false, mayBeWorking: Bool = true) {
            self.id = id
            self.isShell = isShell
            self.mayBeWorking = mayBeWorking
        }
    }

    public var sessionId: String?
    public var agentId: String?
    public var cwd: String?
    public var source: String?
    public var trigger: String?
    public var backgroundTasks: [BackgroundTask]?
    public var hookEventName: String?
    public var toolName: String?
    public var notificationType: String?
    public var errorRecoverable: Bool?
    public var isInterrupt: Bool
    public var sessionCronCount: Int?

    private enum CodingKeys: String, CodingKey {
        case sessionID = "session_id"
        case camelSessionID = "sessionId"
        case conversationID = "conversation_id"
        case agentID = "agent_id"
        case cwd
        case workspaceRoots = "workspace_roots"
        case source
        case trigger
        case backgroundTasks = "background_tasks"
        case hookEventName = "hook_event_name"
        case toolName = "tool_name"
        case notificationType = "notification_type"
        case errorRecoverable = "recoverable"
        case isInterrupt = "is_interrupt"
        case sessionCrons = "session_crons"
    }

    public init(
        sessionId: String? = nil,
        agentId: String? = nil,
        cwd: String? = nil,
        source: String? = nil,
        trigger: String? = nil,
        backgroundTasks: [BackgroundTask]? = nil,
        hookEventName: String? = nil,
        toolName: String? = nil,
        notificationType: String? = nil,
        errorRecoverable: Bool? = nil,
        sessionCronCount: Int? = nil,
        isInterrupt: Bool = false
    ) {
        self.sessionId = sessionId
        self.agentId = agentId
        self.cwd = cwd
        self.source = source
        self.trigger = trigger
        self.backgroundTasks = backgroundTasks
        self.hookEventName = hookEventName
        self.toolName = toolName
        self.notificationType = notificationType
        self.errorRecoverable = errorRecoverable
        self.sessionCronCount = sessionCronCount
        self.isInterrupt = isInterrupt
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        sessionId = try values.decodeIfPresent(String.self, forKey: .sessionID)
            ?? values.decodeIfPresent(String.self, forKey: .camelSessionID)
            ?? values.decodeIfPresent(String.self, forKey: .conversationID)
        agentId = try values.decodeIfPresent(String.self, forKey: .agentID)
        cwd = try (try? values.decodeIfPresent([String].self, forKey: .workspaceRoots))?.first
            ?? values.decodeIfPresent(String.self, forKey: .cwd)
        source = try values.decodeIfPresent(String.self, forKey: .source)
        trigger = try values.decodeIfPresent(String.self, forKey: .trigger)
        backgroundTasks = try values.decodeIfPresent(
            [WireBackgroundTask].self, forKey: .backgroundTasks
        )?.map(\.summary)
        hookEventName = try values.decodeIfPresent(String.self, forKey: .hookEventName)
        toolName = try values.decodeIfPresent(String.self, forKey: .toolName)
        notificationType = try values.decodeIfPresent(String.self, forKey: .notificationType)
        errorRecoverable = try values.decodeIfPresent(Bool.self, forKey: .errorRecoverable)
        isInterrupt = (try? values.decodeIfPresent(Bool.self, forKey: .isInterrupt)) ?? false
        sessionCronCount = (try? values.decodeIfPresent(
            [OpaqueJSONValue].self, forKey: .sessionCrons
        ))?.map(\.count)
    }

    public var hasSessionCrons: Bool { (sessionCronCount ?? 0) > 0 }

    public var hasBackgroundTaskSnapshot: Bool { backgroundTasks != nil }

    public var hasBackgroundTasks: Bool { backgroundWork != .none }

    public var backgroundWork: BackgroundWork { backgroundWork(excludingTaskID: nil) }

    public func backgroundWork(excludingTaskID excluded: String?) -> BackgroundWork {
        var work = BackgroundWork.none
        for task in backgroundTasks ?? [] where task.mayBeWorking {
            if let excluded, task.id == excluded { continue }
            if !task.isShell { return .agent }
            work = .shellOnly
        }
        return work
    }

    public var runningBackgroundTaskIDs: Set<String>? {
        guard let backgroundTasks else { return nil }
        var ids: Set<String> = []
        for task in backgroundTasks {
            guard let id = task.id, !id.isEmpty else { return nil }
            if task.mayBeWorking { ids.insert(id) }
        }
        return ids
    }

    public func recordID(agent: AgentID, event: String) -> String? {
        func nonempty(_ value: String?) -> String? {
            value.flatMap { $0.isEmpty ? nil : $0 }
        }

        let isSubagentEdge = event == "SubagentStart" || event == "SubagentStop"
        let parent = nonempty(sessionId)
        guard let parent else { return nil }
        let child = agent == .qwen || agent == .kimi ? nil : nonempty(agentId)
        guard !isSubagentEdge || child != nil else { return nil }
        return HookRecordID(agent: agent, parentID: parent, childID: child)?.encoded
    }
}

private struct WireBackgroundTask: Decodable {
    let id: String?
    let type: String?
    let status: String?

    private enum CodingKeys: String, CodingKey { case id, type, status }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try? values.decode(String.self, forKey: .id)
        type = try? values.decode(String.self, forKey: .type)
        status = try? values.decode(String.self, forKey: .status)
    }

    private static let shellTypes: Set<String> = [
        "shell", "monitor", "local_bash", "background_shell",
    ]

    private static let terminalStatuses: Set<String> = [
        "idle", "done", "success", "succeeded", "complete", "completed", "finished",
        "failed", "error", "terminated", "exited", "aborted", "expired", "skipped",
        "crashed", "killed", "cancelled", "canceled", "timed_out",
    ]

    var summary: HookPayload.BackgroundTask {
        let normalizedType = type?.trimmingCharacters(in: .whitespaces).lowercased() ?? ""
        let normalizedStatus = status?.trimmingCharacters(in: .whitespaces).lowercased() ?? ""
        return HookPayload.BackgroundTask(
            id: id,
            isShell: Self.shellTypes.contains(normalizedType),
            mayBeWorking: !Self.terminalStatuses.contains(normalizedStatus)
        )
    }
}

private struct OpaqueJSONValue: Decodable {
    init(from decoder: Decoder) throws {}
}
