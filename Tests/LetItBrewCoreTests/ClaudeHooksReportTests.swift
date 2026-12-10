import Testing
import Foundation
@testable import LetItBrewCore

@Test func reportsAFreshInstallAsHealthy() throws {
    let data = try ClaudeHooks.install(into: nil, cliPath: "/opt/letitbrew")
    let report = ClaudeHooks.report(for: data, cliPath: "/opt/letitbrew")
    #expect(report.healthy == Set(ClaudeHooks.events))
    #expect(report.isHealthy)
    #expect(!report.isAbsent)
}

@Test func reportsAnEmptyFileAsAllMissing() {
    let report = ClaudeHooks.report(for: nil, cliPath: "/opt/letitbrew")
    #expect(report.missing == Set(ClaudeHooks.events))
    #expect(report.isAbsent)
    #expect(!report.isHealthy)
}

@Test func reportsADriftedPathAsStale() throws {
    let data = try ClaudeHooks.install(into: nil, cliPath: "/old/letitbrew")
    let report = ClaudeHooks.report(for: data, cliPath: "/new/letitbrew")
    #expect(report.stale == Set(ClaudeHooks.events))
    #expect(report.healthy.isEmpty)
    #expect(report.duplicated.isEmpty)
    #expect(report.orphaned.isEmpty)
    #expect(report.missing.isEmpty)
    #expect(!report.isHealthy)
    #expect(!report.isAbsent)
}

@Test func reportsADoubledEntryAsDuplicated() throws {
    let data = Data("""
    {"hooks":{"Stop":[
      {"hooks":[{"type":"command","command":"a; : # __letitbrew_hook"}]},
      {"hooks":[{"type":"command","command":"b; : # __letitbrew_hook"}]}]}}
    """.utf8)
    let report = ClaudeHooks.report(for: data, cliPath: "/opt/letitbrew")
    #expect(report.duplicated == ["Stop"])
    #expect(report.healthy.isEmpty)
    #expect(report.stale.isEmpty)
    #expect(report.orphaned.isEmpty)
    #expect(report.missing == Set(ClaudeHooks.events).subtracting(["Stop"]))
    #expect(!report.isHealthy)
    #expect(!report.isAbsent)
}

@Test func reportsAnEntryUnderARetiredEventAsOrphaned() {
    let data = Data("""
    {"hooks":{"LegacyEvent":[{"hooks":[{"type":"command","command":"x; : # __letitbrew_hook"}]}]}}
    """.utf8)
    let report = ClaudeHooks.report(for: data, cliPath: "/opt/letitbrew")
    #expect(report.orphaned == ["LegacyEvent"])
    #expect(report.missing == Set(ClaudeHooks.events))
    #expect(report.healthy.isEmpty)
    #expect(report.stale.isEmpty)
    #expect(report.duplicated.isEmpty)
    #expect(!report.isHealthy)
    #expect(!report.isAbsent)
}

@Test func foreignHooksAloneReportAsMissingNotUnhealthy() {
    let data = Data("""
    {"hooks":{"PreToolUse":[{"matcher":"Bash","hooks":[{"type":"command","command":"rtk hook claude"}]}]}}
    """.utf8)
    let report = ClaudeHooks.report(for: data, cliPath: "/opt/letitbrew")
    #expect(report.missing == Set(ClaudeHooks.events))
    #expect(report.healthy.isEmpty)
    #expect(report.stale.isEmpty)
    #expect(report.orphaned.isEmpty)
    #expect(report.duplicated.isEmpty)
    #expect(report.isAbsent)
    #expect(!report.isHealthy)
}

@Test func unreadableSettingsReportAsAbsentRatherThanCrashing() throws {
    let realStopCommand = try ClaudeHooks.hookCommand(event: "Stop", cliPath: "/opt/letitbrew")
    let mixedMalformedEvent = try JSONSerialization.data(withJSONObject: [
        "hooks": [
            "PreToolUse": "not an array",
            "Stop": [["hooks": [["type": "command", "command": realStopCommand]]]],
        ],
    ] as [String: Any])

    let malformed: [Data] = [
        Data("not json".utf8),
        Data(),
        Data("[1,2,3]".utf8),
        Data(#"{"hooks":[1,2,3]}"#.utf8),
        mixedMalformedEvent,
    ]
    for data in malformed {
        let report = ClaudeHooks.report(for: data, cliPath: "/opt/letitbrew")
        #expect(report.missing == Set(ClaudeHooks.events))
        #expect(report.healthy.isEmpty)
        #expect(report.stale.isEmpty)
        #expect(report.duplicated.isEmpty)
        #expect(report.orphaned.isEmpty)
        #expect(report.isAbsent)
        #expect(!report.isHealthy)
    }
}
