import Foundation

public enum HookFile {
    public static func ownershipComment(marker: String) -> String { ": # \(marker)" }

    public static func isOurs(_ entry: Any, marker: String) -> Bool {
        ((entry as? [String: Any])?["command"] as? String)?
            .hasSuffix(ownershipComment(marker: marker)) ?? false
    }

    public static func ourCommands(in groups: [Any], marker: String) -> [String] {
        groups.flatMap { group -> [String] in
            guard let group = group as? [String: Any],
                  let entries = group["hooks"] as? [Any] else { return [] }
            return entries
                .filter { isOurs($0, marker: marker) }
                .compactMap { ($0 as? [String: Any])?["command"] as? String }
        }
    }

    public static func strip(_ groups: [Any], marker: String) -> [Any] {
        groups.compactMap { group -> Any? in
            guard var group = group as? [String: Any],
                  let entries = group["hooks"] as? [Any] else { return group }
            let kept = entries.filter { !isOurs($0, marker: marker) }
            if kept.count == entries.count { return group }
            if kept.isEmpty { return nil }
            group["hooks"] = kept
            return group
        }
    }

    public static func sweep(_ hooks: [String: Any], marker: String) -> [String: Any] {
        var result = hooks
        for (event, value) in hooks {
            guard let groups = value as? [Any] else { continue }
            guard !ourCommands(in: groups, marker: marker).isEmpty else { continue }
            let kept = strip(groups, marker: marker)
            if kept.isEmpty { result.removeValue(forKey: event) } else { result[event] = kept }
        }
        return result
    }

    public static func entry(command: String, timeout: Int, matcher: String?) -> [String: Any] {
        var group: [String: Any] = [
            "hooks": [
                ["type": "command", "command": command, "timeout": timeout] as [String: Any],
            ],
        ]
        if let matcher { group["matcher"] = matcher }
        return group
    }

    public static func report(
        hooks: [String: Any]?,
        events: [String],
        marker: String,
        expectedCommand: (String) -> String
    ) -> HookInstallReport {
        var report = HookInstallReport()
        guard let hooks else {
            report.missing = Set(events)
            return report
        }

        for (event, value) in hooks {
            guard let groups = value as? [Any] else { continue }
            let ours = ourCommands(in: groups, marker: marker)
            guard !ours.isEmpty else { continue }
            guard events.contains(event) else {
                report.orphaned.insert(event)
                continue
            }
            if ours.count > 1 {
                report.duplicated.insert(event)
            } else if ours[0] != expectedCommand(event) {
                report.stale.insert(event)
            } else {
                report.healthy.insert(event)
            }
        }

        report.missing = Set(events)
            .subtracting(report.healthy)
            .subtracting(report.stale)
            .subtracting(report.duplicated)
        return report
    }
}
