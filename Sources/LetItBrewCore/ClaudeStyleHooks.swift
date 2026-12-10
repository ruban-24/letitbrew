import Foundation

public struct ClaudeStyleHooks: Sendable {
    public let agent: AgentID
    public let marker: String
    public let timeout: Int
    public let events: [String: String]

    public func hookCommand(event: String, cliPath: String) throws -> String {
        guard cliPath.hasPrefix("/") else { throw ClaudeHooks.RelativeCLIPath(cliPath) }
        return "c=\(ClaudeHooks.shellSingleQuoted(cliPath)); "
            + "[ -x \"$c\" ] || c=\(ClaudeHooks.shellSingleQuoted(ClaudeHooks.fallbackCLIPath)); "
            + "\"$c\" hook \(agent.rawValue) \(events[event] ?? event) >/dev/null 2>&1; "
            + HookFile.ownershipComment(marker: marker)
    }

    public func install(into data: Data?, cliPath: String) throws -> Data {
        var root = try ClaudeHooks.parseRoot(data)
        let existing = try ClaudeHooks.hooksDictionary(root)
        try ClaudeHooks.requireEventArrays(existing)
        var hooks = HookFile.sweep(existing, marker: marker)
        for event in events.keys.sorted() {
            var groups = (hooks[event] as? [Any]) ?? []
            groups.append(["hooks": [[
                "type": "command",
                "command": try hookCommand(event: event, cliPath: cliPath),
                "timeout": timeout,
                "name": "Let It Brew",
            ] as [String: Any]]])
            hooks[event] = groups
        }
        root["hooks"] = hooks
        return try ClaudeHooks.serialize(root)
    }

    public func remove(from data: Data?) throws -> Data {
        var root = try ClaudeHooks.parseRoot(data)
        let existing = try ClaudeHooks.hooksDictionary(root)
        try ClaudeHooks.requireEventArrays(existing)
        let hooks = HookFile.sweep(existing, marker: marker)
        if hooks.isEmpty { root.removeValue(forKey: "hooks") } else { root["hooks"] = hooks }
        return try ClaudeHooks.serialize(root)
    }

    public func report(for data: Data?, cliPath: String) -> HookInstallReport {
        let hooks: [String: Any]? = try? {
            let hooks = try ClaudeHooks.hooksDictionary(try ClaudeHooks.parseRoot(data))
            try ClaudeHooks.requireEventArrays(hooks)
            return hooks
        }()
        return HookFile.report(
            hooks: hooks,
            events: Array(events.keys),
            marker: marker,
            expectedCommand: { (try? hookCommand(event: $0, cliPath: cliPath)) ?? "" }
        )
    }
}

public enum GeminiHooks {
    public static let marker = "__letitbrew_gemini_hook"

    public static let adapter = ClaudeStyleHooks(
        agent: .gemini,
        marker: marker,
        timeout: 5_000,
        events: [
            "SessionStart": "SessionStart",
            "BeforeAgent": "UserPromptSubmit",
            "BeforeTool": "PreToolUse",
            "AfterTool": "PostToolUse",
            "Notification": "Notification",
            "AfterAgent": "Stop",
            "SessionEnd": "SessionEnd",
        ]
    )

    public static func settingsURL(
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) -> URL {
        let root = environment["GEMINI_CLI_HOME"].map(URL.init(fileURLWithPath:)) ?? home
        return root.appendingPathComponent(".gemini", isDirectory: true)
            .appendingPathComponent("settings.json")
    }
}

public enum QwenHooks {
    public static let marker = "__letitbrew_qwen_hook"

    public static let adapter = ClaudeStyleHooks(
        agent: .qwen,
        marker: marker,
        timeout: 5,
        events: Dictionary(uniqueKeysWithValues: [
            "SessionStart", "UserPromptSubmit", "PreToolUse", "PostToolUse",
            "PostToolUseFailure", "Notification", "Stop", "StopFailure", "SessionEnd",
        ].map { ($0, $0) })
    )

    public static func settingsURL(
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) -> URL {
        let root = environment["QWEN_HOME"].map(URL.init(fileURLWithPath:))
            ?? home.appendingPathComponent(".qwen", isDirectory: true)
        return root.appendingPathComponent("settings.json")
    }
}
