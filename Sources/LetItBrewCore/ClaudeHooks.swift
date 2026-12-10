import Foundation

public enum ClaudeHooks {
    public static let marker = "__letitbrew_hook"

    public static let events = [
        "SessionStart", "UserPromptSubmit", "PreToolUse", "PostToolUse",
        "PermissionRequest", "Notification", "PreCompact", "PostCompact",
        "SubagentStart", "SubagentStop", "Stop", "StopFailure", "SessionEnd",
    ]

    static let matcherEvents: Set<String> = ["PreToolUse", "PostToolUse"]

    public static let fallbackCLIPath = "/Applications/Let It Brew.app/Contents/Helpers/letitbrew"

    public static func settingsURL(
        home: URL = FileManager.default.homeDirectoryForCurrentUser
    ) -> URL {
        home.appendingPathComponent(".claude", isDirectory: true)
            .appendingPathComponent("settings.json")
    }

    public static func shellSingleQuoted(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    public struct RelativeCLIPath: Error, Equatable {
        public let cliPath: String
        public init(_ cliPath: String) { self.cliPath = cliPath }
    }

    public static func hookCommand(event: String, cliPath: String) throws -> String {
        guard cliPath.hasPrefix("/") else { throw RelativeCLIPath(cliPath) }
        return "[ -n \"$CURSOR_VERSION\" ] && [ -n \"$CURSOR_PROJECT_DIR\" ] "
            + "&& /usr/bin/grep -qs \(CursorHooks.marker) \"$HOME/.cursor/hooks.json\" && exit 0; "
            + "c=\(shellSingleQuoted(cliPath)); [ -x \"$c\" ] || c=\(shellSingleQuoted(fallbackCLIPath)); "
            + "\"$c\" hook claude \(event) >/dev/null 2>&1; \(HookFile.ownershipComment(marker: marker))"
    }

    public struct SettingsUnreadable: Error, Equatable {
        public let event: String?
        public init(event: String? = nil) { self.event = event }
    }

    public static func read(at url: URL) throws -> Data? {
        do {
            return try Data(contentsOf: url)
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return nil
        } catch {
            throw SettingsUnreadable()
        }
    }

    static func parseRoot(_ data: Data?) throws -> [String: Any] {
        guard let data else { return [:] }
        guard let parsed = try? JSONSerialization.jsonObject(with: data),
              let root = parsed as? [String: Any] else {
            throw SettingsUnreadable()
        }
        return root
    }

    static func hooksDictionary(_ root: [String: Any]) throws -> [String: Any] {
        guard let value = root["hooks"] else { return [:] }
        guard let dict = value as? [String: Any] else { throw SettingsUnreadable() }
        return dict
    }

    static func requireEventArrays(_ hooks: [String: Any]) throws {
        for (event, value) in hooks where !(value is [Any]) {
            throw SettingsUnreadable(event: event)
        }
    }

    static func serialize(_ root: [String: Any]) throws -> Data {
        try JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys])
    }

    public static func install(into data: Data?, cliPath: String) throws -> Data {
        var root = try parseRoot(data)
        let existingHooks = try hooksDictionary(root)
        try requireEventArrays(existingHooks)
        var hooks = HookFile.sweep(existingHooks, marker: marker)

        for event in events {
            var groups = (hooks[event] as? [Any]) ?? []
            groups.append(HookFile.entry(
                command: try hookCommand(event: event, cliPath: cliPath),
                timeout: 5,
                matcher: matcherEvents.contains(event) ? "*" : nil
            ))
            hooks[event] = groups
        }

        root["hooks"] = hooks
        return try serialize(root)
    }

    public static func remove(from data: Data?) throws -> Data {
        var root = try parseRoot(data)
        let existingHooks = try hooksDictionary(root)
        try requireEventArrays(existingHooks)

        let hooks = HookFile.sweep(existingHooks, marker: marker)
        if hooks.isEmpty { root.removeValue(forKey: "hooks") } else { root["hooks"] = hooks }
        return try serialize(root)
    }

    public static func report(for data: Data?, cliPath: String) -> HookInstallReport {
        let hooks: [String: Any]? = try? {
            let hooks = try hooksDictionary(try parseRoot(data))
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
