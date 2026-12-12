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
    case manual
    case board

    static var requested: DesignPreviewMenuState? {
        ProcessInfo.processInfo.environment["LETITBREW_DESIGN_PREVIEW_MENU"].flatMap(Self.init(rawValue:))
    }
}

enum DesignPreviewClosedLid {
    static var requestsSetup: Bool {
        ProcessInfo.processInfo.environment["LETITBREW_DESIGN_PREVIEW_CLOSED_LID"] == "setup"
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

extension LetItBrewAppModel {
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
        case .working, .paused, .manual:
            [
                designPreviewSession("claude", state: .working, cwd: "/Projects/snoozy", activeTime: 5_160, now: now),
                designPreviewSession("codex", state: .working, cwd: "/Projects/website", activeTime: 2_520, now: now),
            ]
        case .needsYou:
            [
                designPreviewSession("claude", state: .waiting, cwd: "/Projects/snoozy", activeTime: 30, now: now),
                designPreviewSession("codex", state: .working, cwd: "/Projects/website", activeTime: 2_520, now: now),
            ]
        case .idle:
            []
        case .board:
            [
                designPreviewSession("claude", state: .waiting, cwd: "/Projects/snoozy", activeTime: 30, now: now),
                designPreviewSession("gemini", state: .waiting, cwd: "/Projects/docs", activeTime: 720, now: now),
                designPreviewSession("codex", state: .working, cwd: "/Projects/website", activeTime: 2_520, now: now),
                designPreviewSession("cursor", state: .working, cwd: "/Projects/website", activeTime: 960, now: now),
            ]
        }
        let holds = menu == .board
            ? [HoldRecord(pid: 4_182, label: "npm run build", startedAt: now.addingTimeInterval(-1_520))]
            : []
        let model = preview(
            sessions: sessions,
            holds: holds,
            power: PowerState(onBattery: true, batteryPercent: 89, thermal: .nominal),
            now: now
        )
        if menu == .paused { model.allowMacToSleep() }
        if menu == .board { model.dismissAlertsTip() }
        if menu == .manual { model.startManualSession(.duration(7_200)) }
        let lastEnd = Calendar.current.date(bySettingHour: 18, minute: 58, second: 0, of: now) ?? now
        let lastStretch = DateInterval(start: lastEnd.addingTimeInterval(-5_160), end: lastEnd)
        model.configureDesignPreview(
            awakeSince: menu == .idle || menu == .paused ? nil : now.addingTimeInterval(-5_160),
            lastStretch: lastStretch,
            closedLidEnabled: true,
            closedLidState: closedLidSetup
                ? .approvalRequired(message: LoginItemsWording.current.approvalInstructions)
                : .ready,
            connectedAgents: menu == .board ? Set(AgentID.allCases) : [.claude, .codex]
        )
        return model
    }

    private static func designPreviewSession(
        _ tool: String,
        state: SessionState,
        cwd: String,
        activeTime: TimeInterval,
        now: Date
    ) -> SessionRecord {
        SessionRecord(
            id: "preview-\(tool)", tool: tool, state: state,
            detail: state == .waiting ? SessionWaitDetail.approval : "running-command",
            cwd: cwd, pid: nil,
            updatedAt: now, lastEvent: state == .waiting ? "PermissionRequest" : "PreToolUse",
            startedAt: now.addingTimeInterval(-activeTime), accumulatedWorkingTime: activeTime
        )
    }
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
                detail: "snoozy · Waiting for your approval",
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
            NotchEarView(state: ear, open: {})
                .frame(width: geometry.panelFrame.width, height: geometry.panelFrame.height)
                .offset(x: geometry.panelFrame.minX)
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .onAppear {
                    ear.look = model.look
                    ear.mood = model.mood
                    ear.toolTip = model.menuBarToolTip
                    ear.islandRect = geometry.islandRect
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
#endif
