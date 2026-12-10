import Testing
import Foundation
@testable import LetItBrewCore

private func object(_ data: Data) throws -> [String: Any] {
    try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
}

private func commands(_ root: [String: Any], event: String) throws -> [String] {
    let hooks = try #require(root["hooks"] as? [String: Any])
    let groups = try #require(hooks[event] as? [Any])
    return groups.compactMap { group in
        guard let group = group as? [String: Any],
              let entries = group["hooks"] as? [Any],
              let entry = entries.first as? [String: Any]
        else { return nil }
        return entry["command"] as? String
    }
}

private func mixedOwnershipFile() throws -> Data {
    let claudeEntry: [String: Any] = [
        "type": "command",
        "command": "letitbrew hook Stop; : # \(ClaudeHooks.marker)",
    ]
    let codexEntry: [String: Any] = [
        "type": "command",
        "command": "letitbrew hook Stop; : # \(CodexHooks.marker)",
    ]
    let foreignEntry: [String: Any] = [
        "type": "command",
        "command": "/usr/local/bin/not-ours",
    ]
    return try JSONSerialization.data(withJSONObject: [
        "hooks": [
            "Stop": [
                ["hooks": [claudeEntry]],
                ["hooks": [codexEntry]],
                ["hooks": [foreignEntry]],
            ]
        ]
    ] as [String: Any])
}

@Test func claudeRemoveLeavesCodexOwnedEntriesAlone() throws {
    let remaining = try commands(try object(try ClaudeHooks.remove(from: mixedOwnershipFile())),
                                 event: "Stop")

    #expect(!remaining.contains { $0.contains(ClaudeHooks.marker) })
    #expect(remaining.contains { $0.contains(CodexHooks.marker) })
    #expect(remaining.contains("/usr/local/bin/not-ours"))
}

@Test func codexRemoveLeavesClaudeOwnedEntriesAlone() throws {
    let remaining = try commands(try object(try CodexHooks.remove(from: mixedOwnershipFile())),
                                 event: "Stop")

    #expect(!remaining.contains { $0.contains(CodexHooks.marker) })
    #expect(remaining.contains { $0.contains(ClaudeHooks.marker) })
    #expect(remaining.contains("/usr/local/bin/not-ours"))
}

@Test func neitherRemoveTreatsTheOthersMarkerAsItsOwnPrefix() {
    let claudeEntry: [String: Any] = [
        "type": "command",
        "command": "x; \(HookFile.ownershipComment(marker: ClaudeHooks.marker))",
    ]
    let codexEntry: [String: Any] = [
        "type": "command",
        "command": "x; \(HookFile.ownershipComment(marker: CodexHooks.marker))",
    ]

    #expect(HookFile.isOurs(claudeEntry, marker: ClaudeHooks.marker))
    #expect(!HookFile.isOurs(claudeEntry, marker: CodexHooks.marker))
    #expect(HookFile.isOurs(codexEntry, marker: CodexHooks.marker))
    #expect(!HookFile.isOurs(codexEntry, marker: ClaudeHooks.marker))
}

@Test func everyAgentOwnershipMarkerIsUniqueAndNonOverlapping() {
    let markers = [
        ClaudeHooks.marker, CodexHooks.marker, CopilotHooks.marker,
        OpenCodePlugin.marker,
    ]
    #expect(Set(markers).count == 4)
    for marker in markers {
        #expect(markers.filter { $0 != marker }.allSatisfy {
            !marker.contains($0) && !$0.contains(marker)
        })
    }
}
