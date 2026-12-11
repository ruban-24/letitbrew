import CoreFoundation
import Foundation

public enum CopilotHooks {
    public static let marker = "__snoozy_copilot_hook"

    private static func isOwnedEntry(_ entry: Any) -> Bool {
        ((entry as? [String: Any])?["bash"] as? String)?
            .hasSuffix(HookFile.ownershipComment(marker: marker)) ?? false
    }

    private static func sweepOwnedEntries(_ hooks: [String: Any]) -> [String: Any] {
        var result = hooks
        for (event, value) in hooks {
            guard let entries = value as? [Any] else { continue }
            let retained = entries.filter { !isOwnedEntry($0) }
            guard retained.count != entries.count else { continue }
            if retained.isEmpty { result.removeValue(forKey: event) }
            else { result[event] = retained }
        }
        return result
    }

    private static func reportOwnedEntries(
        hooks: [String: Any]?, cliPath: String
    ) -> HookInstallReport {
        var report = HookInstallReport()
        let expectedEvents = Set(events)
        guard let hooks else { report.missing = expectedEvents; return report }
        for (event, value) in hooks {
            guard let entries = value as? [Any] else { continue }
            let owned = entries.filter(isOwnedEntry)
            guard !owned.isEmpty else { continue }
            guard expectedEvents.contains(event) else { report.orphaned.insert(event); continue }
            if owned.count > 1 { report.duplicated.insert(event) }
            else if let command = (owned[0] as? [String: Any])?["bash"] as? String,
                    command == (try? hookCommand(event: event, cliPath: cliPath)) {
                report.healthy.insert(event)
            } else { report.stale.insert(event) }
        }
        report.missing = expectedEvents
            .subtracting(report.healthy)
            .subtracting(report.stale)
            .subtracting(report.duplicated)
        return report
    }

    public static let events = [
        "SessionStart", "UserPromptSubmit", "PermissionRequest", "PreToolUse", "PostToolUse",
        "PostToolUseFailure", "Notification", "ErrorOccurred", "Stop", "SessionEnd",
    ]

    public static let fallbackCLIPath = ClaudeHooks.fallbackCLIPath

    public static func hooksURL(
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) -> URL {
        let copilotHome = environment["COPILOT_HOME"].map(URL.init(fileURLWithPath:))
            ?? home.appendingPathComponent(".copilot", isDirectory: true)
        return copilotHome
            .appendingPathComponent("hooks", isDirectory: true)
            .appendingPathComponent("snoozy.json")
    }

    public struct RelativeCLIPath: Error, Equatable {
        public let cliPath: String
        public init(_ cliPath: String) { self.cliPath = cliPath }
    }

    public struct SettingsUnreadable: Error, Equatable {
        public init() {}
    }

    public static func hookCommand(event: String, cliPath: String) throws -> String {
        guard cliPath.hasPrefix("/") else { throw RelativeCLIPath(cliPath) }
        return "c=\(ClaudeHooks.shellSingleQuoted(cliPath)); "
            + "[ -x \"$c\" ] || c=\(ClaudeHooks.shellSingleQuoted(fallbackCLIPath)); "
            + "\"$c\" hook copilot \(event) >/dev/null 2>&1; "
            + HookFile.ownershipComment(marker: marker)
    }

    static func parseRoot(_ data: Data?) throws -> [String: Any] {
        guard let data else { return [:] }
        guard !data.isEmpty,
              let value = try? JSONSerialization.jsonObject(with: data),
              let root = value as? [String: Any] else {
            throw SettingsUnreadable()
        }
        return root
    }

    static func requireSupportedVersion(_ root: [String: Any]) throws {
        guard let value = root["version"] else { return }
        guard let version = value as? NSNumber,
              CFGetTypeID(version) != CFBooleanGetTypeID(),
              version.doubleValue == 1 else {
            throw SettingsUnreadable()
        }
    }

    static func hooksDictionary(_ root: [String: Any]) throws -> [String: Any] {
        guard let value = root["hooks"] else { return [:] }
        guard let hooks = value as? [String: Any] else { throw SettingsUnreadable() }
        for value in hooks.values where !(value is [Any]) {
            throw SettingsUnreadable()
        }
        return hooks
    }

    static func serialize(_ root: [String: Any]) throws -> Data {
        try JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys])
    }

    public static func install(into data: Data?, cliPath: String) throws -> Data {
        var root = try parseRoot(data)
        try requireSupportedVersion(root)
        let existingHooks = try hooksDictionary(root)
        var hooks = sweepOwnedEntries(existingHooks)

        for event in events {
            var entries = (hooks[event] as? [Any]) ?? []
            entries.append([
                "bash": try hookCommand(event: event, cliPath: cliPath),
                "type": "command",
                "timeoutSec": 5,
            ])
            hooks[event] = entries
        }

        root["version"] = 1
        root["hooks"] = hooks
        return try serialize(root)
    }

    public static func remove(from data: Data?) throws -> Data? {
        var root = try parseRoot(data)
        try requireSupportedVersion(root)
        let existingHooks = try hooksDictionary(root)
        let hooks = sweepOwnedEntries(existingHooks)

        root["version"] = 1
        if hooks.isEmpty {
            root.removeValue(forKey: "hooks")
        } else {
            root["hooks"] = hooks
        }
        guard root.keys.contains(where: { $0 != "version" }) else { return nil }
        return try serialize(root)
    }

    public static func report(for data: Data?, cliPath: String) -> HookInstallReport {
        let hooks: [String: Any]? = try? {
            let root = try parseRoot(data)
            try requireSupportedVersion(root)
            return try hooksDictionary(root)
        }()

        return reportOwnedEntries(hooks: hooks, cliPath: cliPath)
    }
}
