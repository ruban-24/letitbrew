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
    case sessions
    case mixed
    case collision

    static var requested: DesignPreviewMenuState? {
        ProcessInfo.processInfo.environment["LETITBREW_DESIGN_PREVIEW_MENU"].flatMap(Self.init(rawValue:))
    }
}

enum DesignPreviewClosedLid {
    static var requestsSetup: Bool {
        ProcessInfo.processInfo.environment["LETITBREW_DESIGN_PREVIEW_CLOSED_LID"] == "setup"
    }
}

enum DesignPreviewSession {
    static func selectedID(in plan: MenuBoardPlan) -> String? {
        guard let shortID = ProcessInfo.processInfo.environment["LETITBREW_DESIGN_PREVIEW_SESSION"] else { return nil }
        return plan.sessionIDs.first { plan.slot($0)?.shortID == shortID }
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
        case .sessions:
            designPreviewSessions([
                .init("41aa", "codex", "spymouse", minutes: 16),
                .init("8d02", "codex", "spymouse", minutes: 14),
                .init("b7c3", "codex", "blender", minutes: 14),
                .init("5e19", "codex", "teleprompter", minutes: 22),
                .init("c064", "codex", "teleprompter", minutes: 9),
                .init("27fd", "codex", "spy-t02", minutes: 15),
            ], now: now)
        case .mixed:
            designPreviewSessions([
                .init("2db1", "claude", "snoozy", .waiting, minutes: 30),
                .init("c462", "codex", "snoozy", minutes: 41),
                .init("7d20", "gemini", "snoozy", minutes: 12),
                .init("3e5a", "claude", "snoozy", .monitoring, minutes: 63),
                .init("142c", "codex", "website", minutes: 35),
                .init("8cf1", "cursor", "website", minutes: 27),
                .init("96e4", "opencode", "website", minutes: 21),
                .init("7f3a", "codex", "website", minutes: 18),
                .init("c5b0", "codex", "website", minutes: 18),
                .init("e817", "codex", "website", minutes: 4),
                .init("09d6", "claude", "notes", .idle, minutes: 5),
            ], now: now)
        case .collision:
            designPreviewSessions([
                .init("7f3a", "codex", "website", minutes: 18),
                .init("c5b0", "codex", "website", minutes: 18),
                .init("61de", "claude", "website", minutes: 18),
                .init("b7c3", "codex", "blender", minutes: 18),
            ], now: now)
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
        if [.board, .sessions, .mixed, .collision].contains(menu) { model.dismissAlertsTip() }
        if menu == .manual { model.startManualSession(.duration(7_200)) }
        if menu == .mixed { model.startManualSession(.duration(2_875)) }
        let lastEnd = Calendar.current.date(bySettingHour: 18, minute: 58, second: 0, of: now) ?? now
        let lastStretch = DateInterval(start: lastEnd.addingTimeInterval(-5_160), end: lastEnd)
        model.configureDesignPreview(
            awakeSince: menu == .idle || menu == .paused ? nil : now.addingTimeInterval(-5_160),
            lastStretch: lastStretch,
            closedLidEnabled: true,
            closedLidState: closedLidSetup
                ? .approvalRequired(message: LoginItemsWording.current.approvalInstructions)
                : .ready,
            connectedAgents: menu == .board || menu == .mixed ? Set(AgentID.allCases) : [.claude, .codex]
        )
        return model
    }

    private struct DesignPreviewRow {
        enum State {
            case working
            case monitoring
            case waiting
            case idle
        }

        let shortID: String
        let tool: String
        let folder: String
        let state: State
        let minutes: Double

        init(_ shortID: String, _ tool: String, _ folder: String, _ state: State = .working, minutes: Double) {
            self.shortID = shortID
            self.tool = tool
            self.folder = folder
            self.state = state
            self.minutes = minutes
        }
    }

    private static func designPreviewSessions(_ rows: [DesignPreviewRow], now: Date) -> [SessionRecord] {
        rows.enumerated().map { index, row in
            let updatedAt = now.addingTimeInterval(-Double(index) / 10)
            let state: SessionState = switch row.state {
            case .working, .monitoring: .working
            case .waiting: .waiting
            case .idle: .idle
            }
            let detail: String? = switch row.state {
            case .working: "running-command"
            case .monitoring: SessionWorkDetail.backgroundShell
            case .waiting: SessionWaitDetail.approval
            case .idle: nil
            }
            return SessionRecord(
                id: "preview-\(row.shortID)", tool: row.tool, state: state, detail: detail,
                cwd: "/Projects/\(row.folder)",
                pid: row.state == .idle ? nil : ProcessInfo.processInfo.processIdentifier,
                updatedAt: updatedAt, lastEvent: row.state == .working ? "PreToolUse" : "Stop",
                startedAt: updatedAt.addingTimeInterval(-row.minutes * 60),
                accumulatedWorkingTime: row.minutes * 60,
                stateChangedAt: row.state == .waiting ? now.addingTimeInterval(-125) : nil
            )
        }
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
