#if DEBUG
import LetItBrewAppCore
import LetItBrewCore
import SwiftUI

enum DesignPreviewWelcomeStep: String {
    case move
    case moveManual
    case hello
    case look
    case agents
    case agentsNone
    case closedLid
    case closedLidWaiting
    case done

    static var requested: DesignPreviewWelcomeStep {
        ProcessInfo.processInfo.environment["LETITBREW_DESIGN_PREVIEW_STEP"].flatMap(Self.init(rawValue:)) ?? .hello
    }

    var welcomeStep: WelcomeStep? {
        switch self {
        case .move, .moveManual: nil
        case .hello: .hello
        case .look: .lookAndPlacement
        case .agents, .agentsNone: .agents
        case .closedLid, .closedLidWaiting: .closedLid
        case .done: .done
        }
    }
}

extension LetItBrewAppModel {
    @MainActor
    static func designPreview(welcome step: DesignPreviewWelcomeStep) -> LetItBrewAppModel {
        let model = preview(sessions: [])
        model.configureDesignPreview(
            awakeSince: nil,
            lastStretch: nil,
            closedLidEnabled: step == .closedLidWaiting || step == .done,
            closedLidState: step == .closedLidWaiting
                ? .approvalRequired(message: LoginItemsWording.current.approvalInstructions)
                : .ready,
            connectedAgents: step == .agents ? [.claude] : []
        )
        return model
    }
}

struct WelcomeDesignPreview: View {
    let step: DesignPreviewWelcomeStep
    let model: LetItBrewAppModel

    var body: some View {
        if let welcomeStep = step.welcomeStep {
            WelcomeFlowView(
                start: welcomeStep,
                agentGrid: agentGrid,
                openedLoginItems: step == .closedLidWaiting,
                saveStep: { _ in },
                finish: {}
            )
                .environmentObject(model)
        } else {
            MoveToApplicationsView(
                plan: MoveToApplicationsPlan.make(
                    app: URL(fileURLWithPath: step == .move ? "/Volumes/Snoozy/Snoozy.app" : "/Users/Shared/Snoozy.app"),
                    diskImageMountPoints: [URL(fileURLWithPath: "/Volumes/Snoozy")]
                ),
                operations: DesignPreviewMoveOperations()
            )
        }
    }

    private var agentGrid: WelcomeAgentGrid {
        guard step != .agentsNone else { return WelcomeAgentGrid(detected: [], connected: []) }
        var grid = WelcomeAgentGrid(detected: [.codex, .opencode, .copilot, .pi, .cursor], connected: [.claude])
        for agent in [AgentID.opencode, .copilot, .pi, .cursor] {
            grid.toggle(agent)
        }
        return grid
    }
}

private struct DesignPreviewMoveOperations: MoveToApplicationsOperations {
    private struct PreviewOnly: Error {}

    func itemExists(at url: URL) -> Bool { false }
    func appIsRunning(at url: URL) -> Bool { false }
    func copyApp(from source: URL, to destination: URL) throws { throw PreviewOnly() }
    func trashItem(at url: URL) throws { throw PreviewOnly() }
    func moveItem(from source: URL, to destination: URL) throws { throw PreviewOnly() }
    func removeItem(at url: URL) {}
    func openApp(at url: URL) async throws { throw PreviewOnly() }
    func detachVolumeWhenThisCopyQuits(_ volume: URL) throws { throw PreviewOnly() }
}
#endif
