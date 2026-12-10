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

@Test func everyAgentUsesASnoozyMarker() {
    #expect(ClaudeHooks.marker == "__snoozy_hook")
    #expect(CodexHooks.marker == "__snoozy_codex_hook")
    #expect(CopilotHooks.marker == "__snoozy_copilot_hook")
    #expect(OpenCodePlugin.marker == "__snoozy_opencode_plugin")
    #expect(PiExtension.marker == "__snoozy_pi_extension")
    #expect(CursorHooks.marker == "__snoozy_cursor_hook")
    #expect(GeminiHooks.marker == "__snoozy_gemini_hook")
    #expect(QwenHooks.marker == "__snoozy_qwen_hook")
    #expect(KimiHooks.marker == "__snoozy_kimi_hook")
}

@Test func hooksFallBackToTheSnoozyHelper() throws {
    #expect(ClaudeHooks.fallbackCLIPath == "/Applications/Snoozy.app/Contents/Helpers/snoozy")
    let command = try ClaudeHooks.hookCommand(event: "Stop", cliPath: "/opt/snoozy")
    #expect(command.contains("'/Applications/Snoozy.app/Contents/Helpers/snoozy'"))
    #expect(!command.contains("Let It Brew"))
}

@Test func removingSnoozyHooksKeepsLetItBrewHooksAsForeign() throws {
    let letItBrewClaude = "c='/Applications/Let It Brew.app/Contents/Helpers/letitbrew'; \"$c\" hook Stop; : # __letitbrew_hook"
    let letItBrewCodex = "c='/Applications/Let It Brew.app/Contents/Helpers/letitbrew'; \"$c\" hook codex Stop; : # __letitbrew_codex_hook"
    let entry = { (command: String) -> [String: Any] in ["hooks": [["type": "command", "command": command]]] }
    let installed = try object(try ClaudeHooks.install(into: try JSONSerialization.data(withJSONObject: [
        "hooks": ["Stop": [entry(letItBrewClaude), entry(letItBrewCodex)]]
    ] as [String: Any]), cliPath: "/opt/snoozy"))
    #expect(try commands(installed, event: "Stop").contains { $0.contains(ClaudeHooks.marker) })

    let afterClaude = try ClaudeHooks.remove(from: try JSONSerialization.data(withJSONObject: installed))
    let afterBoth = try object(try CodexHooks.remove(from: afterClaude))
    #expect(try commands(afterBoth, event: "Stop") == [letItBrewClaude, letItBrewCodex])
}
