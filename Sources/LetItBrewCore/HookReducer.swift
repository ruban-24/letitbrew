import Foundation

public enum SessionState: String, Codable, Sendable, Equatable {
    case working
    case waiting = "awaiting_input"
    case idle

    public var isInTurn: Bool {
        self != .idle
    }
}

public enum SessionWaitDetail {
    public static let question = "waiting-question"
    public static let approval = "waiting-approval"
}

public enum SessionWorkDetail {
    public static let backgroundShell = "background-shell"
    public static let backgroundAgent = "background-agent"
    public static let scheduledTasks = "scheduled-tasks"

    public static func isMonitoring(_ detail: String?) -> Bool {
        detail == backgroundShell || detail == backgroundAgent || detail == scheduledTasks
    }
}

public enum HookEffect: Equatable, Sendable {
    case set(SessionState, detail: String?)
    case end
}

public enum HookReducer {
    public static func reduce(
        agent: AgentID,
        event: String,
        toolName: String?,
        notificationType: String?,
        source: String? = nil,
        trigger: String? = nil,
        backgroundWork: HookPayload.BackgroundWork = .none,
        hasSessionCrons: Bool = false,
        errorRecoverable: Bool? = nil,
        isInterrupt: Bool = false
    ) -> HookEffect? {
        switch event {
        case "SessionStart":
            if agent == .claude {
                return ["startup", "resume", "clear"].contains(source)
                    ? .set(.idle, detail: nil) : nil
            }
            return source == "compact" ? nil : .set(.idle, detail: nil)
        case "PreCompact":
            return nil
        case "PostCompact":
            return agent == .claude && trigger == "manual" ? .set(.idle, detail: nil) : nil
        case "Interrupt":
            return agent == .codex || agent == .kimi ? .set(.idle, detail: nil) : nil
        case "SubagentStart":
            return .set(.working, detail: nil)
        case "UserPromptSubmit", "PostToolUse":
            return .set(.working, detail: nil)
        case "PostToolUseFailure":
            if agent == .qwen {
                return isInterrupt ? .set(.idle, detail: nil) : .set(.working, detail: nil)
            }
            return agent == .copilot ? .set(.working, detail: nil) : nil
        case "PreToolUse":
            if isUserQuestionTool(agent: agent, toolName: toolName) {
                return .set(.waiting, detail: SessionWaitDetail.question)
            }
            return .set(.working, detail: toolName.map(detailToken(forTool:)))
        case "PermissionRequest":
            if agent == .copilot, isUserQuestionTool(agent: agent, toolName: toolName) {
                return .set(.waiting, detail: SessionWaitDetail.question)
            }
            return agent == .opencode || agent == .kimi
                ? .set(.waiting, detail: SessionWaitDetail.approval)
                : nil
        case "Notification":
            if notificationType == "idle_prompt" {
                return .set(.idle, detail: nil)
            }
            if agent == .claude, notificationType == "permission_prompt" {
                return .set(.waiting, detail: SessionWaitDetail.approval)
            }
            if (agent == .qwen && notificationType == "permission_prompt")
                || (agent == .gemini && notificationType == "ToolPermission") {
                return .set(.waiting, detail: SessionWaitDetail.approval)
            }
            if agent == .copilot,
               ["permission_prompt", "elicitation_dialog"].contains(notificationType) {
                return .set(.waiting, detail: SessionWaitDetail.approval)
            }
            return nil
        case "UserInputRequested":
            return agent == .opencode || agent == .pi
                ? .set(.waiting, detail: SessionWaitDetail.question)
                : nil
        case "UserInputResolved":
            return agent == .opencode || agent == .pi || agent == .kimi
                ? .set(.working, detail: nil) : nil
        case "Stop":
            switch backgroundWork {
            case .none:
                return hasSessionCrons
                    ? .set(.working, detail: SessionWorkDetail.scheduledTasks)
                    : .set(.idle, detail: nil)
            case .shellOnly: return .set(.working, detail: SessionWorkDetail.backgroundShell)
            case .agent: return .set(.working, detail: SessionWorkDetail.backgroundAgent)
            }
        case "StopFailure":
            return .set(.idle, detail: nil)
        case "ErrorOccurred":
            return errorRecoverable == false ? .set(.idle, detail: nil) : nil
        case "SubagentStop", "SessionEnd":
            return .end
        default:
            return nil
        }
    }

    static func detailToken(forTool tool: String) -> String {
        switch tool {
        case "Bash", "BashOutput", "KillShell": return "running-command"
        case "Edit", "Write", "NotebookEdit": return "editing-file"
        case "Read", "Glob", "Grep": return "reading-code"
        case "WebFetch", "WebSearch": return "searching-web"
        case "Task", "Agent": return "running-subagent"
        default: return "tool:\(tool)"
        }
    }

    private static func isUserQuestionTool(agent: AgentID, toolName: String?) -> Bool {
        switch (agent, toolName) {
        case (.copilot, "ask_user"), (.copilot, "ask_user_question"),
             (.copilot, "AskUserQuestion"),
             (.claude, "AskUserQuestion"),
             (.codex, "request_user_input"),
             (.gemini, "ask_user"),
             (.qwen, "ask_user_question"), (.qwen, "AskUserQuestion"),
             (.kimi, "AskUserQuestion"):
            true
        default:
            false
        }
    }

}
