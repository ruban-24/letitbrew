import Foundation

public enum CodexHooks {
    public static let marker = "__letitbrew_codex_hook"

    public static let events = [
        "SessionStart", "UserPromptSubmit", "PreToolUse",
        "PostToolUse", "PermissionRequest", "PreCompact", "PostCompact",
        "SubagentStart", "SubagentStop", "Stop", "SessionEnd", "Interrupt",
    ]

    public static let appServerEvents = Set(events.map(appServerEventName))

    public static let optionalAppServerEvents: Set<String> = [appServerEventName("Interrupt")]

    private static func appServerEventName(_ event: String) -> String {
        event.prefix(1).lowercased() + event.dropFirst()
    }

    static func timeout(event: String) -> Int {
        event == "Interrupt" ? 3 : 5
    }

    public static let fallbackCLIPath = ClaudeHooks.fallbackCLIPath

    public static let needsUserApprovalNote =
        "Codex installs new hooks untrusted. Approve Let It Brew's hooks in Codex to activate them."

    private static let defaultDescription = "Let It Brew keep-awake hooks"

    public static func hooksURL(
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) -> URL {
        let base = environment["CODEX_HOME"].map { URL(fileURLWithPath: $0) }
            ?? home.appendingPathComponent(".codex", isDirectory: true)
        return base.appendingPathComponent("hooks.json")
    }

    public struct RelativeCLIPath: Error, Equatable {
        public let cliPath: String
        public init(_ cliPath: String) { self.cliPath = cliPath }
    }

    public static func hookCommand(event: String, cliPath: String) throws -> String {
        guard cliPath.hasPrefix("/") else { throw RelativeCLIPath(cliPath) }
        return "c=\(ClaudeHooks.shellSingleQuoted(cliPath)); "
            + "[ -x \"$c\" ] || c=\(ClaudeHooks.shellSingleQuoted(fallbackCLIPath)); "
            + "\"$c\" hook codex \(event) >/dev/null 2>&1; \(HookFile.ownershipComment(marker: marker))"
    }

    public struct HooksUnreadable: Error, Equatable {
        public enum Reason: Equatable, Sendable {
            case unparseable
            case ioFailure(description: String)
            case invalidTopLevelKey
            case malformedEventValue
        }

        public let key: String?
        public let reason: Reason
        public init(key: String? = nil, reason: Reason) {
            self.key = key
            self.reason = reason
        }
    }

    public static func read(at url: URL) throws -> Data? {
        do {
            return try Data(contentsOf: url)
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return nil
        } catch {
            throw HooksUnreadable(reason: .ioFailure(description: "\(error)"))
        }
    }

    static func parseRoot(_ data: Data?) throws -> [String: Any] {
        guard let data else { return [:] }
        guard !data.isEmpty,
              let parsed = try? JSONSerialization.jsonObject(with: data),
              let root = parsed as? [String: Any] else {
            throw HooksUnreadable(reason: .unparseable)
        }
        return root
    }

    static func validateTopLevel(_ root: [String: Any]) throws -> (description: String?, hooks: [String: Any]) {
        for key in root.keys where key != "description" && key != "hooks" {
            throw HooksUnreadable(key: key, reason: .invalidTopLevelKey)
        }

        let description: String?
        if let value = root["description"] {
            guard let string = value as? String else {
                throw HooksUnreadable(key: "description", reason: .invalidTopLevelKey)
            }
            description = string
        } else {
            description = nil
        }

        let hooks: [String: Any]
        if let value = root["hooks"] {
            guard let dict = value as? [String: Any] else {
                throw HooksUnreadable(key: "hooks", reason: .invalidTopLevelKey)
            }
            hooks = dict
        } else {
            hooks = [:]
        }

        return (description, hooks)
    }

    static func requireEventArrays(_ hooks: [String: Any]) throws {
        for (event, value) in hooks where !(value is [Any]) {
            throw HooksUnreadable(key: event, reason: .malformedEventValue)
        }
    }

    static func serialize(description: String?, hooks: [String: Any]) throws -> Data {
        var root: [String: Any] = ["hooks": hooks]
        if let description { root["description"] = description }
        return try JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys])
    }

    public static func install(into data: Data?, cliPath: String) throws -> Data {
        let root = try parseRoot(data)
        let (description, existingHooks) = try validateTopLevel(root)
        try requireEventArrays(existingHooks)
        var hooks = HookFile.sweep(existingHooks, marker: marker)

        for event in events {
            var groups = (hooks[event] as? [Any]) ?? []
            groups.append(HookFile.entry(
                command: try hookCommand(event: event, cliPath: cliPath),
                timeout: timeout(event: event),
                matcher: nil
            ))
            hooks[event] = groups
        }

        let resolvedDescription = data == nil ? defaultDescription : description
        return try serialize(description: resolvedDescription, hooks: hooks)
    }

    public static func remove(from data: Data?) throws -> Data {
        let root = try parseRoot(data)
        let (description, existingHooks) = try validateTopLevel(root)
        try requireEventArrays(existingHooks)
        let hooks = HookFile.sweep(existingHooks, marker: marker)
        return try serialize(description: description, hooks: hooks)
    }

    public static func report(for data: Data?, cliPath: String) -> HookInstallReport {
        let hooks: [String: Any]? = try? {
            let root = try parseRoot(data)
            let (_, hooks) = try validateTopLevel(root)
            try requireEventArrays(hooks)
            return hooks
        }()
        return HookFile.report(
            hooks: hooks,
            events: events,
            marker: marker,
            expectedCommand: { (try? hookCommand(event: $0, cliPath: cliPath)) ?? "" }
        )
    }
}
