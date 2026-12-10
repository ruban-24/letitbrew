import Foundation
import Testing
import LetItBrewCore
@testable import LetItBrewAppCore

@Suite struct WelcomeAgentsTests {
    private let home = URL(fileURLWithPath: "/Users/test")
    private let environment: [String: String] = [:]

    private var targets: [AgentID: URL] {
        [
            .claude: ClaudeHooks.settingsURL(home: home),
            .codex: CodexHooks.hooksURL(home: home, environment: environment),
            .opencode: OpenCodePlugin.pluginURL(home: home, environment: environment),
            .pi: PiExtension.extensionURL(home: home, environment: environment),
            .copilot: CopilotHooks.hooksURL(home: home, environment: environment),
        ]
    }

    @Test func agentIsDetectedWhenItsOwnFolderExists() {
        let folders: Set<String> = [
            "/Users/test/.claude",
            "/Users/test/.copilot",
            "/Users/test/.config/opencode",
            "/Users/test/.pi/agent",
        ]
        let detected = WelcomeAgents.detected(targets: targets) { folders.contains($0.path) }
        #expect(detected == [.claude, .opencode, .copilot, .pi])
    }

    @Test func nothingIsDetectedOnAFreshMac() {
        #expect(WelcomeAgents.detected(targets: targets) { _ in false }.isEmpty)
    }

    @Test func connectsOnlyTheCheckedAgentsThatAreNotConnectedYet() {
        let toConnect = WelcomeAgents.toConnect(
            listed: [.claude, .codex, .cursor, .gemini],
            checked: ["codex", "gemini", "claude"],
            alreadyConnected: ["claude"]
        )
        #expect(toConnect == ["codex", "gemini"])
    }

    @Test func uncheckedAgentsAreNeverConnected() {
        #expect(WelcomeAgents.toConnect(
            listed: [.claude, .codex],
            checked: [],
            alreadyConnected: []
        ).isEmpty)
    }

    @Test func listsDetectedAndAlreadyConnectedAgentsInAgentOrder() {
        #expect(WelcomeAgents.listed(detected: [.cursor, .claude], connected: ["gemini"])
            == [.claude, .cursor, .gemini])
    }
}
