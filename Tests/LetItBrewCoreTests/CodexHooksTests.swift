import Testing
import Foundation
@testable import LetItBrewCore

@Test func appServerTrustEventsCoverEveryInstalledCodexHook() {
    #expect(CodexHooks.appServerEvents == Set([
        "sessionStart", "userPromptSubmit", "preToolUse", "postToolUse",
        "permissionRequest", "preCompact", "postCompact", "subagentStart",
        "subagentStop", "stop", "sessionEnd", "interrupt",
    ]))
    #expect(CodexHooks.optionalAppServerEvents == ["interrupt"])
    #expect(CodexHooks.optionalAppServerEvents.isSubset(of: CodexHooks.appServerEvents))
}

private func object(_ data: Data) throws -> [String: Any] {
    try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
}

@Test func codexOmitsTheNotificationEvent() {
    #expect(!CodexHooks.events.contains("Notification"))
    #expect(CodexHooks.events == ["SessionStart", "UserPromptSubmit", "PreToolUse",
                                  "PostToolUse", "PermissionRequest", "PreCompact",
                                  "PostCompact", "SubagentStart", "SubagentStop", "Stop",
                                  "SessionEnd", "Interrupt"])
}

@Test func topLevelHasOnlyDescriptionAndHooks() throws {
    let root = try object(try CodexHooks.install(into: nil, cliPath: "/opt/letitbrew"))
    #expect(Set(root.keys) == ["description", "hooks"])
}

@Test func installIntoAnExistingFileWithNoDescriptionDoesNotAddOne() throws {
    let existing = Data(#"{"hooks":{}}"#.utf8)
    let root = try object(try CodexHooks.install(into: existing, cliPath: "/opt/letitbrew"))
    #expect(root["description"] == nil)
}

@Test func uninstallPreservesAGenuineUserDescriptionVerbatim() throws {
    let existing = Data(#"{"description":"my own hooks config","hooks":{}}"#.utf8)
    let installed = try CodexHooks.install(into: existing, cliPath: "/opt/letitbrew")
    let root = try object(try CodexHooks.remove(from: installed))
    let description = try #require(root["description"] as? String)
    #expect(description == "my own hooks config")
}

@Test func uninstallOnAFileWithNoDescriptionProducesNoDescriptionKey() throws {
    let existing = Data(#"{"hooks":{}}"#.utf8)
    let installed = try CodexHooks.install(into: existing, cliPath: "/opt/letitbrew")
    let root = try object(try CodexHooks.remove(from: installed))
    #expect(root["description"] == nil)
    #expect(Set(root.keys) == ["hooks"])
}

@Test func uninstallDoesNotDeleteADescriptionThatCoincidentallyMatchesOurDefault() throws {
    let installed = try CodexHooks.install(into: nil, cliPath: "/opt/letitbrew")
    let root = try object(try CodexHooks.remove(from: installed))
    let description = try #require(root["description"] as? String)
    #expect(description == "Let It Brew keep-awake hooks")
}

@Test func unknownTopLevelKeyThrowsRatherThanBeingSilentlyDropped() {
    let existing = Data(#"{"description":"mine","hooks":{},"somethingElse":1}"#.utf8)
    #expect(throws: CodexHooks.HooksUnreadable(key: "somethingElse", reason: .invalidTopLevelKey)) {
        _ = try CodexHooks.install(into: existing, cliPath: "/opt/letitbrew")
    }
    #expect(throws: CodexHooks.HooksUnreadable(key: "somethingElse", reason: .invalidTopLevelKey)) {
        _ = try CodexHooks.remove(from: existing)
    }
}

@Test func wrongTypedDescriptionThrowsRatherThanBeingCoerced() {
    let existing = Data(#"{"description":42,"hooks":{}}"#.utf8)
    #expect(throws: CodexHooks.HooksUnreadable(key: "description", reason: .invalidTopLevelKey)) {
        _ = try CodexHooks.install(into: existing, cliPath: "/opt/letitbrew")
    }
}

@Test func preservesTheUsersOwnCodexHooks() throws {
    let existing = Data("""
    {"description":"mine",
     "hooks":{"Stop":[{"hooks":[{"type":"command","command":"my own thing"}]}]}}
    """.utf8)
    let root = try object(try CodexHooks.install(into: existing, cliPath: "/opt/letitbrew"))
    let hooks = try #require(root["hooks"] as? [String: Any])
    let groups = try #require(hooks["Stop"] as? [Any])
    try #require(groups.count == 2)

    let foreignGroup = try #require(groups[0] as? [String: Any])
    let foreignEntries = try #require(foreignGroup["hooks"] as? [Any])
    try #require(foreignEntries.count == 1)
    let foreignEntry = try #require(foreignEntries.first as? [String: Any])
    let foreignCommand = try #require(foreignEntry["command"] as? String)
    #expect(foreignCommand == "my own thing")

    let ourGroup = try #require(groups[1] as? [String: Any])
    let ourEntries = try #require(ourGroup["hooks"] as? [Any])
    try #require(ourEntries.count == 1)
    let ourEntry = try #require(ourEntries.first as? [String: Any])
    #expect(HookFile.isOurs(ourEntry, marker: CodexHooks.marker))
}

@Test func codexMarkerIsDistinctFromClaudes() {
    #expect(CodexHooks.marker != ClaudeHooks.marker)
    #expect(!CodexHooks.marker.contains(ClaudeHooks.marker))
    #expect(!ClaudeHooks.marker.contains(CodexHooks.marker))
}

@Test func hookCommandUsesTheCodexMarkerAndPinsExitZero() throws {
    let command = try CodexHooks.hookCommand(event: "Stop", cliPath: "/opt/letitbrew")
    #expect(command.contains(CodexHooks.marker))
    #expect(!command.contains(ClaudeHooks.marker))
    #expect(command.contains("hook codex Stop"))
    #expect(command.contains(">/dev/null 2>&1"))
    #expect(command.contains(": #"))
}

@Test func codexHookCommandRejectsARelativeCLIPath() {
    #expect(throws: CodexHooks.RelativeCLIPath.self) {
        _ = try CodexHooks.hookCommand(event: "PreToolUse", cliPath: "relative/letitbrew")
    }
    #expect(throws: CodexHooks.RelativeCLIPath.self) {
        _ = try CodexHooks.install(into: nil, cliPath: "relative/letitbrew")
    }
}

@Test func honoursCodexHomeEnvironmentVariable() {
    let home = URL(fileURLWithPath: "/Users/me")
    #expect(CodexHooks.hooksURL(home: home, environment: [:]).path
            == "/Users/me/.codex/hooks.json")
    #expect(CodexHooks.hooksURL(home: home, environment: ["CODEX_HOME": "/elsewhere/cdx"]).path
            == "/elsewhere/cdx/hooks.json")
}

@Test func reinstallIsIdempotent() throws {
    let once = try CodexHooks.install(into: nil, cliPath: "/opt/letitbrew")
    let twice = try CodexHooks.install(into: once, cliPath: "/opt/letitbrew")
    #expect(CodexHooks.report(for: twice, cliPath: "/opt/letitbrew").isHealthy)
}

@Test func removeStripsOnlyOurs() throws {
    let existing = Data("""
    {"description":"mine","hooks":{"Stop":[{"hooks":[{"type":"command","command":"my own thing"}]}]}}
    """.utf8)
    let installed = try CodexHooks.install(into: existing, cliPath: "/opt/letitbrew")
    let root = try object(try CodexHooks.remove(from: installed))
    let hooks = try #require(root["hooks"] as? [String: Any])
    #expect(Set(hooks.keys) == ["Stop"])
    let groups = try #require(hooks["Stop"] as? [Any])
    try #require(groups.count == 1)
    let group = try #require(groups.first as? [String: Any])
    let entries = try #require(group["hooks"] as? [Any])
    try #require(entries.count == 1)
    let entry = try #require(entries.first as? [String: Any])
    let command = try #require(entry["command"] as? String)
    #expect(command == "my own thing")
    #expect(!HookFile.isOurs(entry, marker: CodexHooks.marker))
}

@Test func reportsFreshInstallAsHealthyAndAbsentAsMissing() throws {
    let data = try CodexHooks.install(into: nil, cliPath: "/opt/letitbrew")
    #expect(CodexHooks.report(for: data, cliPath: "/opt/letitbrew").healthy == Set(CodexHooks.events))
    #expect(CodexHooks.report(for: nil, cliPath: "/opt/letitbrew").missing == Set(CodexHooks.events))
}

@Test func codexReportsADriftedPathAsStale() throws {
    let data = try CodexHooks.install(into: nil, cliPath: "/old/letitbrew")
    let report = CodexHooks.report(for: data, cliPath: "/new/letitbrew")
    #expect(report.stale == Set(CodexHooks.events))
    #expect(report.healthy.isEmpty)
    #expect(report.duplicated.isEmpty)
    #expect(report.orphaned.isEmpty)
    #expect(report.missing.isEmpty)
    #expect(!report.isHealthy)
    #expect(!report.isAbsent)
}

@Test func codexReportsADoubledEntryAsDuplicated() throws {
    let data = Data("""
    {"hooks":{"Stop":[
      {"hooks":[{"type":"command","command":"a; : # \(CodexHooks.marker)"}]},
      {"hooks":[{"type":"command","command":"b; : # \(CodexHooks.marker)"}]}]}}
    """.utf8)
    let report = CodexHooks.report(for: data, cliPath: "/opt/letitbrew")
    #expect(report.duplicated == ["Stop"])
    #expect(report.healthy.isEmpty)
    #expect(report.stale.isEmpty)
    #expect(report.orphaned.isEmpty)
    #expect(report.missing == Set(CodexHooks.events).subtracting(["Stop"]))
    #expect(!report.isHealthy)
    #expect(!report.isAbsent)
}

@Test func codexReportsAnEntryUnderARetiredEventAsOrphaned() {
    let data = Data("""
    {"hooks":{"LegacyEvent":[{"hooks":[{"type":"command","command":"x; : # \(CodexHooks.marker)"}]}]}}
    """.utf8)
    let report = CodexHooks.report(for: data, cliPath: "/opt/letitbrew")
    #expect(report.orphaned == ["LegacyEvent"])
    #expect(report.missing == Set(CodexHooks.events))
    #expect(report.healthy.isEmpty)
    #expect(report.stale.isEmpty)
    #expect(report.duplicated.isEmpty)
    #expect(!report.isHealthy)
    #expect(!report.isAbsent)
}

@Test func codexReinstallReplacesAStalePath() throws {
    let old = try CodexHooks.install(into: nil, cliPath: "/old/letitbrew")
    let new = try CodexHooks.install(into: old, cliPath: "/new/letitbrew")
    let root = try object(new)
    let hooks = try #require(root["hooks"] as? [String: Any])
    let groups = try #require(hooks["PreToolUse"] as? [Any])
    try #require(groups.count == 1)
    let group = try #require(groups.first as? [String: Any])
    let entries = try #require(group["hooks"] as? [Any])
    try #require(entries.count == 1)
    let entry = try #require(entries.first as? [String: Any])
    let command = try #require(entry["command"] as? String)
    #expect(command.contains("/new/letitbrew"))
    #expect(!command.contains("/old/letitbrew"))
}

private func requireSoleOwnedEntry(
    _ root: [String: Any], event: String
) throws -> (group: [String: Any], entry: [String: Any]) {
    let hooks = try #require(root["hooks"] as? [String: Any])
    let groups = try #require(hooks[event] as? [Any])
    try #require(groups.count == 1)
    let group = try #require(groups.first as? [String: Any])
    let entries = try #require(group["hooks"] as? [Any])
    try #require(entries.count == 1)
    let entry = try #require(entries.first as? [String: Any])
    #expect(HookFile.isOurs(entry, marker: CodexHooks.marker))
    return (group, entry)
}

@Test func everyEventGetsExactlyOneOwnedEntryAcrossInstallAndReinstallNoMatcher() throws {
    let once = try CodexHooks.install(into: nil, cliPath: "/opt/letitbrew")
    let twice = try CodexHooks.install(into: once, cliPath: "/opt/letitbrew")
    for pass in [once, twice] {
        let root = try object(pass)
        for event in CodexHooks.events {
            let (group, entry) = try requireSoleOwnedEntry(root, event: event)
            #expect(group["matcher"] == nil)
            let timeout = try #require(entry["timeout"] as? Int)
            #expect(timeout == (event == "Interrupt" ? 3 : 5))
        }
    }
}

@Test func rootLevelMalformationsThrowThroughInstallRemoveAndAreAbsentInReport() {
    let malformed: [Data] = [
        Data(),
        Data("not json".utf8),
        Data("[1,2,3]".utf8),
    ]
    for data in malformed {
        #expect(throws: CodexHooks.HooksUnreadable.self) {
            _ = try CodexHooks.install(into: data, cliPath: "/opt/letitbrew")
        }
        #expect(throws: CodexHooks.HooksUnreadable.self) {
            _ = try CodexHooks.remove(from: data)
        }
        let report = CodexHooks.report(for: data, cliPath: "/opt/letitbrew")
        #expect(report.missing == Set(CodexHooks.events))
        #expect(report.healthy.isEmpty)
        #expect(report.stale.isEmpty)
        #expect(report.duplicated.isEmpty)
        #expect(report.orphaned.isEmpty)
        #expect(report.isAbsent)
        #expect(!report.isHealthy)
    }
}

@Test func malformedHooksShapesThrowThroughInstallAndRemove() {
    let malformed: [Data] = [
        Data(#"{"hooks":[1,2,3]}"#.utf8),
        Data(#"{"hooks":{"PreToolUse":"not an array"}}"#.utf8),
    ]
    for data in malformed {
        #expect(throws: CodexHooks.HooksUnreadable.self) {
            _ = try CodexHooks.install(into: data, cliPath: "/opt/letitbrew")
        }
        #expect(throws: CodexHooks.HooksUnreadable.self) {
            _ = try CodexHooks.remove(from: data)
        }
    }
}

@Test func codexMalformedEventValueNamesTheOffendingEventInTheError() {
    let data = Data(#"{"hooks":{"PreToolUse":"not an array"}}"#.utf8)
    let expected = CodexHooks.HooksUnreadable(key: "PreToolUse", reason: .malformedEventValue)
    #expect(throws: expected) {
        _ = try CodexHooks.install(into: data, cliPath: "/opt/letitbrew")
    }
    #expect(throws: expected) {
        _ = try CodexHooks.remove(from: data)
    }
}

@Test func mixedMalformedEventBesideAHealthyOneReportsAsFullyAbsentNotPartial() throws {
    let realStopCommand = try CodexHooks.hookCommand(event: "Stop", cliPath: "/opt/letitbrew")
    let data = Data("""
    {"hooks":{"PreToolUse":"not an array",
               "Stop":[{"hooks":[{"type":"command","command":"\(realStopCommand)"}]}]}}
    """.utf8)
    let report = CodexHooks.report(for: data, cliPath: "/opt/letitbrew")
    #expect(report.missing == Set(CodexHooks.events))
    #expect(report.healthy.isEmpty)
    #expect(report.stale.isEmpty)
    #expect(report.duplicated.isEmpty)
    #expect(report.orphaned.isEmpty)
    #expect(report.isAbsent)
    #expect(!report.isHealthy)
}

@Test func healthyHooksPlusAStrayTopLevelKeyReportsAsAbsentNotHealthy() throws {
    let installed = try CodexHooks.install(into: nil, cliPath: "/opt/letitbrew")
    var root = try object(installed)
    root["somethingElse"] = 1
    let tampered = try JSONSerialization.data(withJSONObject: root)

    let report = CodexHooks.report(for: tampered, cliPath: "/opt/letitbrew")
    #expect(report.missing == Set(CodexHooks.events))
    #expect(report.healthy.isEmpty)
    #expect(report.stale.isEmpty)
    #expect(report.duplicated.isEmpty)
    #expect(report.orphaned.isEmpty)
    #expect(report.isAbsent)
    #expect(!report.isHealthy)
}
