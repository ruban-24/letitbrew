import LetItBrewCore
import Testing
@testable import LetItBrewAppCore

@Suite struct WelcomeShelfTests {
    private func item(_ agent: AgentID, in grid: WelcomeAgentGrid) -> AgentShelfItem? {
        grid.shelf.first { $0.agent == agent }
    }

    @Test func showsEveryAgentInTheUsualOrder() {
        let grid = WelcomeAgentGrid(detected: [.kimi], connected: [.claude])
        #expect(grid.shelf.map(\.agent)
            == [.claude, .codex, .opencode, .copilot, .pi, .cursor, .gemini, .qwen, .kimi])
    }

    @Test func aSelectedAgentIsTickedOutlinedAndCanBeClicked() {
        let codex = item(.codex, in: WelcomeAgentGrid(detected: [.codex], connected: []))
        #expect(codex?.status == "Selected")
        #expect(codex?.mark == .tick)
        #expect(codex?.isOutlined == true)
        #expect(codex?.isEnabled == true)
    }

    @Test func anUnselectedAgentIsAvailableWithAnEmptyRing() {
        var grid = WelcomeAgentGrid(detected: [.codex], connected: [])
        grid.toggle(.codex)
        let codex = item(.codex, in: grid)
        #expect(codex?.status == "Available")
        #expect(codex?.mark == .ring)
        #expect(codex?.isOutlined == false)
        #expect(codex?.isEnabled == true)
    }

    @Test func anAgentConnectedBeforeWelcomeIsLocked() {
        let claude = item(.claude, in: WelcomeAgentGrid(detected: [.claude], connected: [.claude]))
        #expect(claude?.status == "Connected")
        #expect(claude?.mark == .lock)
        #expect(claude?.isOutlined == false)
        #expect(claude?.isEnabled == false)
    }

    @Test func aMissingAgentIsUnmarkedAndCannotBeClicked() {
        let kimi = item(.kimi, in: WelcomeAgentGrid(detected: [.claude], connected: []))
        #expect(kimi?.status == "Not found")
        #expect(kimi?.mark == nil)
        #expect(kimi?.isOutlined == false)
        #expect(kimi?.isEnabled == false)
    }
}

@Suite struct SettingsShelfTests {
    private func item(
        isWatched: Bool,
        _ state: AgentConnectionState,
        disposition: AgentConnectionDisposition = .managed,
        details: [String] = []
    ) -> AgentShelfItem {
        .watching(.gemini, isWatched: isWatched, state: state, disposition: disposition, details: details)
    }

    @Test func aConnectedAgentIsLockedOutlinedAndStillDisconnects() {
        let gemini = item(isWatched: true, .connected)
        #expect(gemini.status == "Connected")
        #expect(gemini.mark == .lock)
        #expect(gemini.isOutlined)
        #expect(gemini.isEnabled)
        #expect(gemini.help == "Disconnect Gemini CLI")
        #expect(gemini.spokenStatus == "Connected")
    }

    @Test func anUnwatchedAgentOffersToConnectWhateverItsHooksSay() {
        for state in [AgentConnectionState.connected, .actionNeeded, .connecting] {
            let gemini = item(isWatched: false, state)
            #expect(gemini.status == "Connect")
            #expect(gemini.mark == nil)
            #expect(!gemini.isOutlined)
            #expect(gemini.isEnabled)
            #expect(gemini.help == "Connect Gemini CLI")
            #expect(gemini.spokenStatus == "Not watched")
        }
    }

    @Test func aConnectingAgentIsChecking() {
        let gemini = item(isWatched: true, .connecting)
        #expect(gemini.state == .checking)
        #expect(gemini.status == "Checking…")
        #expect(gemini.mark == nil)
    }

    @Test(arguments: [
        (AgentConnectionState.actionNeeded, "Action needed"),
        (.couldNotConnect, "Couldn’t connect"),
    ])
    func anAgentThatNeedsAttentionSaysSoAndExplainsWhy(state: AgentConnectionState, status: String) {
        let gemini = item(isWatched: true, state, details: ["Fix the file.", "More."])
        #expect(gemini.needsAttention)
        #expect(gemini.status == status)
        #expect(gemini.help == "Fix the file.")
        #expect(gemini.spokenStatus == "Fix the file.")
        #expect(gemini.mark == nil)
        #expect(gemini.isOutlined)
    }

    @Test func aFailedDisconnectIsReportedOnTheUnwatchedAgent() {
        let gemini = item(
            isWatched: false,
            .couldNotConnect,
            disposition: .disconnectFailed,
            details: ["Permission denied."]
        )
        #expect(gemini.needsAttention)
        #expect(gemini.status == "Couldn’t disconnect")
        #expect(gemini.help == "Permission denied.")
        #expect(!gemini.isOutlined)
    }
}
