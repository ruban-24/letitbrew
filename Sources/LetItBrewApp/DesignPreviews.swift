#if DEBUG
import AppKit
import LetItBrewAppCore
import LetItBrewCore
import SwiftUI

enum DesignPreviewMenuState: String {
    case working
    case needsYou
    case idle
    case paused

    static var requested: DesignPreviewMenuState? {
        ProcessInfo.processInfo.environment["LETITBREW_DESIGN_PREVIEW_MENU"].flatMap(Self.init(rawValue:))
    }
}

enum DesignPreviewClosedLid {
    static var requestsSetup: Bool {
        ProcessInfo.processInfo.environment["LETITBREW_DESIGN_PREVIEW_CLOSED_LID"] == "setup"
    }
}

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

enum DesignPreviewNotchState: String {
    case closed
    case open
    case openSetup
    case peek

    static var requested: DesignPreviewNotchState {
        ProcessInfo.processInfo.environment["LETITBREW_DESIGN_PREVIEW_NOTCH"].flatMap(Self.init(rawValue:)) ?? .closed
    }
}

enum DesignPreviewSettingsState: String {
    case lidAttention
    case lidOff
    case phone
    case uninstall

    static var requested: DesignPreviewSettingsState? {
        ProcessInfo.processInfo.environment["LETITBREW_DESIGN_PREVIEW_SETTINGS"].flatMap(Self.init(rawValue:))
    }
}

extension LetItBrewAppModel {
    @MainActor
    static func designPreview(settings state: DesignPreviewSettingsState?) -> LetItBrewAppModel {
        let model = designPreview(menu: DesignPreviewMenuState.requested ?? .working)
        model.setDesktopAlerts(true)
        switch state {
        case .lidAttention, .lidOff:
            model.configureDesignPreview(
                awakeSince: model.awakeSince,
                lastStretch: model.lastStretch,
                closedLidEnabled: state == .lidAttention,
                closedLidState: state == .lidAttention
                    ? .retryableFailure(.unexpectedDaemonBuild(expected: "46", received: "45"))
                    : .deferredUntilEnabled,
                connectedAgents: [.claude, .codex]
            )
        case .phone:
            model.phoneAlerts.setUp()
        case .uninstall:
            model.showDesignPreviewUninstallConfirmation()
        case nil:
            break
        }
        return model
    }

    @MainActor
    static func designPreview(
        menu: DesignPreviewMenuState?,
        closedLidSetup: Bool = DesignPreviewClosedLid.requestsSetup
    ) -> LetItBrewAppModel {
        guard let menu else {
            let model = designPreview()
            model.configureDesignPreview(
                awakeSince: Date().addingTimeInterval(-5_160),
                lastStretch: nil,
                closedLidEnabled: true,
                connectedAgents: [.claude, .codex]
            )
            return model
        }
        let now = Date()
        let sessions: [SessionRecord] = switch menu {
        case .working, .paused:
            [
                designPreviewSession("claude", state: .working, cwd: "/Projects/snoozy", now: now),
                designPreviewSession("codex", state: .working, cwd: "/Projects/website", now: now),
            ]
        case .needsYou:
            [
                designPreviewSession("claude", state: .waiting, cwd: "/Projects/uatproj", now: now),
                designPreviewSession("codex", state: .working, cwd: "/Projects/snoozy", now: now),
            ]
        case .idle:
            []
        }
        let model = preview(
            sessions: sessions,
            power: PowerState(onBattery: true, batteryPercent: 89, thermal: .nominal),
            now: now
        )
        if menu == .paused { model.allowMacToSleep() }
        let lastEnd = Calendar.current.date(bySettingHour: 18, minute: 58, second: 0, of: now) ?? now
        let lastStretch = DateInterval(start: lastEnd.addingTimeInterval(-5_160), end: lastEnd)
        model.configureDesignPreview(
            awakeSince: menu == .working || menu == .needsYou ? now.addingTimeInterval(-5_160) : nil,
            lastStretch: lastStretch,
            closedLidEnabled: true,
            closedLidState: closedLidSetup
                ? .approvalRequired(message: LoginItemsWording.current.approvalInstructions)
                : .ready,
            connectedAgents: [.claude, .codex]
        )
        return model
    }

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

    private static func designPreviewSession(
        _ tool: String,
        state: SessionState,
        cwd: String,
        now: Date
    ) -> SessionRecord {
        SessionRecord(
            id: "preview-\(tool)", tool: tool, state: state,
            detail: state == .waiting ? SessionWaitDetail.approval : "running-command",
            cwd: cwd, pid: nil,
            updatedAt: now, lastEvent: state == .waiting ? "PermissionRequest" : "PreToolUse",
            startedAt: now.addingTimeInterval(-2_400), accumulatedWorkingTime: 2_400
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

struct NotchDesignPreview: View {
    let state: DesignPreviewNotchState
    @ObservedObject var model: LetItBrewAppModel
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack(alignment: .top) {
            LinearGradient(
                colors: colorScheme == .dark
                    ? [Color(white: 0.1), Color(white: 0.16)]
                    : [SnoozyColors.placementStripStart.opacity(0.6), SnoozyColors.placementStripEnd.opacity(0.6)],
                startPoint: .top,
                endPoint: .bottom
            )
            menuBarStrip
            island
        }
        .frame(width: 720, height: 540)
    }

    private var menuBarStrip: some View {
        HStack(spacing: 16) {
            Image(systemName: "apple.logo")
            Text("Finder").fontWeight(.bold)
            Text("File")
            Text("Edit")
            Spacer()
            Image(systemName: "battery.75percent")
            Text("Fri 11 Dec  7:02 pm").monospacedDigit()
        }
        .font(.system(size: 13))
        .padding(.horizontal, 14)
        .frame(height: 32)
        .background(LinearGradient(
            colors: [SnoozyColors.placementStripStart, SnoozyColors.placementStripEnd],
            startPoint: .leading,
            endPoint: .trailing
        ))
    }

    @ViewBuilder private var island: some View {
        switch state {
        case .closed:
            NotchClosedDesignPreview(model: model)
        case .open, .openSetup:
            NotchIslandDesignPreview(model: model, mode: .open)
        case .peek:
            NotchIslandDesignPreview(model: model, mode: .peek(NotchPeekPresentation(
                sessionID: "preview-claude",
                title: "Claude Code needs you",
                detail: "uatproj · Waiting for your approval",
                agentPID: 1
            )))
        }
    }
}

private struct NotchClosedDesignPreview: View {
    @StateObject private var ear = NotchEarState()
    @ObservedObject var model: LetItBrewAppModel

    private static let geometry = SnoozyNotchEarGeometry.resolve(
        screenFrame: CGRect(x: 0, y: 0, width: 720, height: 460),
        topInset: 32,
        auxiliaryTopLeftMaxX: 267.5,
        auxiliaryTopRightMinX: 452.5
    )

    var body: some View {
        if let geometry = Self.geometry {
            ZStack(alignment: .topLeading) {
                NotchMorphShape(shoulder: 0, cornerRadius: geometry.cornerRadius)
                    .fill(SnoozyColors.notchBlack)
                    .frame(width: geometry.notchRect.width, height: geometry.notchRect.height)
                    .offset(x: geometry.notchRect.minX)
                NotchEarView(state: ear, open: {})
                    .frame(width: geometry.panelFrame.width, height: geometry.panelFrame.height)
                    .offset(x: geometry.panelFrame.minX)
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .onAppear {
                ear.look = model.look
                ear.mood = model.mood
                ear.toolTip = model.menuBarToolTip
                ear.earRect = geometry.earRect
                ear.shoulder = geometry.shoulder
                ear.cornerRadius = geometry.cornerRadius
            }
        }
    }
}

private struct NotchIslandDesignPreview: View {
    @StateObject private var island: NotchIslandState
    let model: LetItBrewAppModel

    init(model: LetItBrewAppModel, mode: NotchIslandState.Mode) {
        self.model = model
        let island = NotchIslandState()
        island.mode = mode
        island.expanded = true
        island.look = model.look
        _island = StateObject(wrappedValue: island)
    }

    var body: some View {
        NotchIslandView(state: island, model: model)
    }
}

struct IconGridDesignPreview: View {
    private let expressions: [(name: String, mood: SnoozyMood, blinking: Bool)] = [
        ("Awake", .awake, false),
        ("Blink", .awake, true),
        ("Needs you", .needsYou, false),
        ("Paused", .paused, false),
        ("Asleep", .asleep, false),
    ]

    var body: some View {
        Grid(horizontalSpacing: 14, verticalSpacing: 12) {
            GridRow {
                Color.clear.frame(width: 1, height: 1)
                ForEach(expressions, id: \.name) { expression in
                    Text(expression.name)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(SnoozyColors.secondaryText)
                }
                Text("Menu bar, 18 pt")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(SnoozyColors.secondaryText)
            }
            ForEach(SnoozyLook.allCases, id: \.self) { look in
                GridRow {
                    Text(look.displayName)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(SnoozyColors.ink)
                        .gridColumnAlignment(.leading)
                    ForEach(expressions, id: \.name) { expression in
                        GridFace(look: look, mood: expression.mood, blinking: expression.blinking)
                        .frame(width: 130, height: 96)
                        .background(RoundedRectangle(cornerRadius: 14).fill(SnoozyColors.logoChip))
                    }
                    menuBarStrip(look)
                }
            }
        }
        .padding(28)
        .background(SnoozyColors.settingsBackground)
    }

    private func menuBarStrip(_ look: SnoozyLook) -> some View {
        HStack(spacing: 14) {
            ForEach([SnoozyMood.awake, .needsYou, .paused, .asleep], id: \.self) { mood in
                Image(nsImage: SnoozyImages.image(look: look, mood: mood, side: 18, style: .menuBar))
            }
        }
        .foregroundStyle(.primary)
        .padding(.horizontal, 12)
        .frame(height: 30)
        .background(RoundedRectangle(cornerRadius: 8).fill(.bar))
    }
}

private struct GridFace: View {
    let look: SnoozyLook
    let mood: SnoozyMood
    let blinking: Bool
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Image(nsImage: SnoozyImages.image(
            look: look,
            mood: mood,
            blinking: blinking,
            side: 64,
            style: colorScheme == .dark ? .onDark : .onLight
        ))
    }
}
#endif
