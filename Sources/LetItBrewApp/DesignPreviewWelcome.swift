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
    case closedLidChecking
    case closedLidProblem
    case closedLidAllowed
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
        case .closedLid, .closedLidWaiting, .closedLidChecking, .closedLidProblem, .closedLidAllowed: .closedLid
        case .done: .done
        }
    }
}

private extension DesignPreviewWelcomeStep {
    var closedLidEnabled: Bool {
        switch self {
        case .closedLidWaiting, .closedLidChecking, .closedLidProblem, .closedLidAllowed, .done: true
        case .move, .moveManual, .hello, .look, .agents, .agentsNone, .closedLid: false
        }
    }

    var closedLidState: DaemonRecoveryState {
        switch self {
        case .closedLidWaiting, .closedLidAllowed:
            .approvalRequired(message: LoginItemsWording.current.approvalInstructions)
        case .closedLidChecking: .checking
        case .closedLidProblem: .retryableFailure(.handshakeTimedOut)
        case .move, .moveManual, .hello, .look, .agents, .agentsNone, .closedLid, .done: .ready
        }
    }
}

extension LetItBrewAppModel {
    @MainActor
    static func designPreview(welcome step: DesignPreviewWelcomeStep) -> LetItBrewAppModel {
        let model = preview(sessions: [])
        model.showDesignPreview(closedLidEnabled: step.closedLidEnabled, state: step.closedLidState, for: step)
        if step == .closedLidAllowed {
            Task {
                try? await Task.sleep(for: .seconds(1))
                model.showDesignPreview(closedLidEnabled: true, state: .ready, for: step)
            }
        }
        return model
    }

    private func showDesignPreview(
        closedLidEnabled: Bool,
        state: DaemonRecoveryState,
        for step: DesignPreviewWelcomeStep
    ) {
        configureDesignPreview(
            awakeSince: nil,
            lastStretch: nil,
            closedLidEnabled: closedLidEnabled,
            closedLidState: state,
            connectedAgents: step == .agents ? [.claude] : []
        )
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
                openedLoginItems: step == .closedLidWaiting || step == .closedLidAllowed,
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
