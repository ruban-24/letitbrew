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

    @Test func theGridShowsAllNineAgentsWithFoundOnesSelected() {
        let grid = WelcomeAgentGrid(detected: [.codex, .claude], connected: [])
        #expect(grid.tiles.map(\.agent) == [
            .claude, .codex, .opencode, .copilot, .pi, .cursor, .gemini, .qwen, .kimi,
        ])
        #expect(grid.tiles.filter(\.isFound).map(\.agent) == [.claude, .codex])
        #expect(grid.tiles.filter(\.isSelected).map(\.agent) == [.claude, .codex])
    }

    @Test func aFoundAgentTogglesOffAndOnAgain() {
        var grid = WelcomeAgentGrid(detected: [.claude, .cursor], connected: [])
        grid.toggle(.cursor)
        #expect(grid.tiles.filter(\.isSelected).map(\.agent) == [.claude])
        grid.toggle(.cursor)
        #expect(grid.tiles.filter(\.isSelected).map(\.agent) == [.claude, .cursor])
    }

    @Test func anAgentThatIsNotFoundCannotBeSelected() {
        var grid = WelcomeAgentGrid(detected: [.claude], connected: [])
        grid.toggle(.kimi)
        #expect(grid.tiles.filter(\.isSelected).map(\.agent) == [.claude])
    }

    @Test func anAlreadyConnectedAgentStaysSelectedBecauseWelcomeNeverDisconnects() {
        var grid = WelcomeAgentGrid(detected: [], connected: [.gemini])
        grid.toggle(.gemini)
        let gemini = grid.tiles.first { $0.agent == .gemini }
        #expect(gemini?.isSelected == true)
        #expect(gemini?.isConnected == true)
    }

    @Test func connectsOnlySelectedAgentsThatAreNotConnectedYet() {
        var grid = WelcomeAgentGrid(detected: [.claude, .codex, .cursor], connected: [.claude])
        grid.toggle(.cursor)
        #expect(grid.toConnect == [.codex])
    }

    @Test func theButtonCountsTheAgentsItWillConnect() {
        var grid = WelcomeAgentGrid(detected: [.claude, .codex], connected: [])
        #expect(grid.primaryTitle == "Connect 2 agents")
        grid.toggle(.codex)
        #expect(grid.primaryTitle == "Connect 1 agent")
        grid.toggle(.claude)
        #expect(grid.primaryTitle == "Continue")
    }

    @Test func theButtonSaysContinueWhenEverySelectedAgentIsAlreadyConnected() {
        #expect(WelcomeAgentGrid(detected: [.claude], connected: [.claude]).primaryTitle == "Continue")
    }

    @Test func aMacWithNoAgentsShowsTheEmptyState() {
        #expect(WelcomeAgentGrid(detected: [], connected: []).hasNoAgents)
        #expect(!WelcomeAgentGrid(detected: [], connected: [.pi]).hasNoAgents)
    }

    @Test func agentsConnectedSinceTheGridWasBuiltShowAsConnectedAndAreNotCountedAgain() {
        var grid = WelcomeAgentGrid(detected: [.claude, .codex], connected: [])
        grid.update(connected: [.claude])
        let claude = grid.tiles.first { $0.agent == .claude }
        #expect(claude?.isConnected == true)
        #expect(grid.toConnect == [.codex])
        #expect(grid.primaryTitle == "Connect 1 agent")
    }

    @Test func anAgentDisconnectedElsewhereIsListedByDetectionAgain() {
        var grid = WelcomeAgentGrid(detected: [], connected: [.pi])
        grid.update(connected: [])
        #expect(grid.hasNoAgents)
    }
}
