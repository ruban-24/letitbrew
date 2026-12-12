import AppKit
import LetItBrewAppCore
import LetItBrewCore
import os
import SwiftUI

@MainActor
final class WelcomeFlowPresenter: NSObject, NSWindowDelegate {
    static let shared = WelcomeFlowPresenter()

    private static let logger = Logger(subsystem: "com.ruban24.snoozy", category: "welcome")
    private enum Keys {
        static let done = "welcomeFlowDone"
        static let step = "welcomeFlowStep"
    }

    private weak var model: LetItBrewAppModel?
    private var launch: (isLoginLaunch: Bool, runsFromApplications: Bool)?
    private var window: NSWindow?
    private var quitsWhenClosed = false

    func attach(_ model: LetItBrewAppModel) {
        self.model = model
        presentIfReady()
    }

    func showMoveToApplicationsOnly() {
        quitsWhenClosed = true
        showMoveToApplications()
    }

    func launched(isLoginLaunch: Bool, runsFromApplications: Bool) {
        launch = (isLoginLaunch, runsFromApplications)
        presentIfReady()
    }

    private func presentIfReady() {
        guard let model, let launch, window == nil else { return }
        self.launch = nil
        let decision = WelcomeFlow.decide(
            done: model.defaults.bool(forKey: Keys.done),
            savedStep: model.defaults.string(forKey: Keys.step),
            isLoginLaunch: launch.isLoginLaunch,
            runsFromApplications: launch.runsFromApplications
        )
        Self.logger.notice("Welcome flow: login launch \(launch.isLoginLaunch), from Applications \(launch.runsFromApplications), decision \(String(describing: decision), privacy: .public)")
        switch decision {
        case .nothing:
            return
        case .moveToApplications:
            showMoveToApplications()
        case .show(let step):
            show(WelcomeFlowView(
                start: step,
                saveStep: { [weak model] in
                    model?.defaults.set($0.rawValue, forKey: Keys.step)
                },
                finish: { [weak self, weak model] in
                    model?.defaults.set(true, forKey: Keys.done)
                    self?.window?.close()
                }
            ).environmentObject(model))
        }
    }

    private func showMoveToApplications() {
        Task {
            let plan = await Task.detached { MoveToApplicationsOperationsLive.currentPlan() }.value
            show(MoveToApplicationsView(plan: plan, operations: MoveToApplicationsOperationsLive()))
        }
    }

    private func show<Content: View>(_ content: Content) {
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: WelcomeStyle.windowSize),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "Welcome to Snoozy"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        let hostingView = NSHostingView(rootView: content)
        hostingView.sizingOptions = []
        window.contentView = hostingView
        window.delegate = self
        window.center()
        self.window = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        (notification.object as? NSWindow)?.contentView = nil
        window = nil
        if quitsWhenClosed {
            NSApp.terminate(nil)
        }
    }
}

enum WelcomeStyle {
    static let windowSize = NSSize(width: 640, height: 580)

    static let bodyText = SnoozyColors.dynamic(light: 0x3A4270, dark: 0xC9CDEB)
    static let glow = SnoozyColors.dynamic(light: 0xFFFFFF, dark: 0x2A3168)
    static let backFill = SnoozyColors.dynamic(light: 0xFFFFFF, dark: 0xFFFFFF, lightAlpha: 0.7, darkAlpha: 0.1)
    static let rowFill = SnoozyColors.dynamic(light: 0xFFFFFF, dark: 0xFFFFFF, lightAlpha: 0.8, darkAlpha: 0.07)
    static let rowBorder = SnoozyColors.dynamic(light: 0x1B2350, dark: 0xFFFFFF, lightAlpha: 0.1, darkAlpha: 0.12)
    static let dotInactive = SnoozyColors.dynamic(light: 0x1B2350, dark: 0xFFFFFF, lightAlpha: 0.18, darkAlpha: 0.22)
    static let waitingDot = SnoozyColors.dynamic(light: 0xE8B931, dark: 0xF6D36B)
    static let allowedTint = SnoozyColors.dynamic(light: 0x2FB35A, dark: 0x4CC873)
    static let heroShadow = SnoozyColors.dynamic(light: 0x1B2350, dark: 0x000000, lightAlpha: 0.18, darkAlpha: 0.4)
    static let pillInk = SnoozyColors.dynamic(light: 0x1F2A66, dark: 0x1B2350)

    static let drawingWindow = SnoozyColors.dynamic(light: 0xF6F6F8, dark: 0x2B2B2F)
    static let drawingBar = SnoozyColors.dynamic(light: 0xECECEF, dark: 0x36363B)
    static let drawingTitle = SnoozyColors.dynamic(light: 0x333333, dark: 0xE5E5EA)
    static let drawingLabel = SnoozyColors.dynamic(light: 0x666666, dark: 0xA0A0A8)
    static let drawingRow = SnoozyColors.dynamic(light: 0xFFF7DB, dark: 0xF6D36B, darkAlpha: 0.16)
    static let drawingRowBorder = SnoozyColors.dynamic(light: 0x000000, dark: 0xFFFFFF, lightAlpha: 0.12, darkAlpha: 0.14)
    static let drawingText = SnoozyColors.dynamic(light: 0x111111, dark: 0xF2F2F5)
    static let drawingSwitchOff = SnoozyColors.dynamic(light: 0x000000, dark: 0xFFFFFF, lightAlpha: 0.14, darkAlpha: 0.22)
}

private struct WelcomeBackground: View {
    var body: some View {
        GeometryReader { proxy in
            let radius = proxy.size.width * 0.6 * 0.7
            LinearGradient(
                colors: [SnoozyColors.glowTop, SnoozyColors.glowBottom],
                startPoint: .top,
                endPoint: .bottom
            )
            .overlay {
                RadialGradient(
                    colors: [WelcomeStyle.glow, WelcomeStyle.glow.opacity(0)],
                    center: .center,
                    startRadius: 0,
                    endRadius: radius
                )
                .frame(width: radius * 2, height: radius * 2)
                .scaleEffect(x: 1, y: (proxy.size.height * 0.45) / (proxy.size.width * 0.6))
                .position(x: proxy.size.width / 2, y: proxy.size.height * 0.32)
            }
        }
    }
}

private struct WelcomePage<Hero: View, Extra: View>: View {
    let step: WelcomeStep?
    let titleTop: CGFloat
    let title: String
    var titleSize: CGFloat = 26
    let sentence: String
    var sentenceIsNote = false
    let primary: String
    var primaryEnabled = true
    var primaryHelp = ""
    var link: String?
    var back: (() -> Void)?
    let primaryAction: () -> Void
    var linkAction: (() -> Void)?
    @ViewBuilder let hero: Hero
    @ViewBuilder let extra: Extra

    var body: some View {
        VStack(spacing: 0) {
            hero
                .frame(maxWidth: .infinity)
                .frame(height: titleTop, alignment: .top)

            VStack(spacing: 0) {
                Text(title)
                    .font(.system(size: titleSize, weight: .bold))
                    .tracking(titleSize >= 26 ? -0.39 : 0)
                    .foregroundStyle(SnoozyColors.ink)
                    .accessibilityAddTraits(.isHeader)
                Text(sentence)
                    .font(.system(size: sentenceIsNote ? 12 : 14))
                    .lineSpacing(sentenceIsNote ? 2 : 4)
                    .foregroundStyle(sentenceIsNote ? SnoozyColors.secondaryText : WelcomeStyle.bodyText)
                    .padding(.top, sentenceIsNote ? 6 : 10)
                extra
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 60)

            Spacer(minLength: 0)

            VStack(spacing: 0) {
                Button(action: primaryAction) {
                    Text(primary)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(SnoozyColors.buttonInk)
                        .frame(width: 260, height: 40)
                        .background(Capsule().fill(SnoozyColors.button))
                        .contentShape(Capsule())
                        .opacity(primaryEnabled ? 1 : 0.55)
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.defaultAction)
                .disabled(!primaryEnabled)
                .help(primaryHelp)

                if let link, let linkAction {
                    Button(link, action: linkAction)
                        .buttonStyle(.plain)
                        .font(.system(size: 12.5))
                        .foregroundStyle(SnoozyColors.secondaryText)
                        .padding(.top, 10)
                }

                if let step {
                    StepDots(current: step)
                        .padding(.top, link == nil ? 18 : 24)
                }
            }
            .padding(.bottom, step == nil ? 46 : 22)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(WelcomeBackground())
        .overlay(alignment: .topLeading) {
            if let back {
                Button(action: back) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(SnoozyColors.secondaryText)
                        .frame(width: 26, height: 26)
                        .background(Circle().fill(WelcomeStyle.backFill))
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.cancelAction)
                .accessibilityLabel("Back")
                .padding(.top, 42)
                .padding(.leading, 18)
            }
        }
        .ignoresSafeArea()
    }
}

private struct StepDots: View {
    let current: WelcomeStep

    var body: some View {
        HStack(spacing: 6) {
            ForEach(WelcomeStep.allCases, id: \.self) { step in
                Capsule()
                    .fill(step == current ? SnoozyColors.button : WelcomeStyle.dotInactive)
                    .frame(width: step == current ? 18 : 6, height: 6)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Step \(current.number) of \(WelcomeStep.count)")
    }
}

private struct WelcomeHero: View {
    let render: SnoozyRender
    let width: CGFloat
    let top: CGFloat
    var shadow = true

    var body: some View {
        SnoozyRenderImage(render)
            .frame(width: width, height: width)
            .shadow(color: shadow ? WelcomeStyle.heroShadow : .clear, radius: 9, y: 14)
            .padding(.top, top)
    }
}

struct WelcomeFlowView: View {
    @EnvironmentObject private var model: LetItBrewAppModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var step: WelcomeStep
    @State private var agentGrid: WelcomeAgentGrid?
    @State private var settledClosedLidStatus: WelcomeClosedLidStatus?
    @State private var turnOnPressed = false
    @State private var openedLoginItems = false
    @State private var sawApprovalWait = false

    let saveStep: (WelcomeStep) -> Void
    let finish: () -> Void

    init(
        start: WelcomeStep,
        agentGrid: WelcomeAgentGrid? = nil,
        openedLoginItems: Bool = false,
        saveStep: @escaping (WelcomeStep) -> Void,
        finish: @escaping () -> Void
    ) {
        _step = State(initialValue: start)
        _agentGrid = State(initialValue: agentGrid)
        _openedLoginItems = State(initialValue: openedLoginItems)
        self.saveStep = saveStep
        self.finish = finish
    }

    var body: some View {
        page
            .id(step)
            .transition(reduceMotion ? .identity : .opacity)
            .onAppear {
                saveStep(step)
                loadAgents()
            }
    }

    private func go(to next: WelcomeStep?) {
        guard let next else { return }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) { step = next }
        saveStep(next)
    }

    @ViewBuilder private var page: some View {
        switch step {
        case .hello: hello
        case .lookAndPlacement: lookAndPlacement
        case .agents: agents
        case .closedLid: closedLid
        case .done: done
        }
    }

    private var hello: some View {
        WelcomePage(
            step: step,
            titleTop: 282,
            title: "Meet Snoozy.",
            sentence: "Snoozy keeps your Mac awake while your agents work, and lets it sleep when they're done working. Even with the lid closed.",
            primary: "Get Started",
            primaryAction: { go(to: step.next) }
        ) {
            WelcomeHero(render: .avatar(model.look, .awake), width: 230, top: 34)
        } extra: { EmptyView() }
    }

    private var lookAndPlacement: some View {
        WelcomePage(
            step: step,
            titleTop: 326,
            title: "Pick your Snoozy Avatar",
            sentence: "Click Snoozy any time to see your agents, pause it, or keep your Mac awake on purpose. You can change both later in Settings.",
            primary: "Continue",
            back: { go(to: step.previous) },
            primaryAction: { go(to: step.next) }
        ) {
            VStack(spacing: model.notchAvailable ? 18 : 12) {
                SnoozyLookPicker(selection: $model.look)
                SnoozyHomePicker(
                    home: $model.snoozyHome,
                    look: model.look,
                    notchAvailable: model.notchAvailable
                )
            }
            .tint(SnoozyColors.ink)
            .foregroundStyle(SnoozyColors.ink)
            .padding(.top, model.notchAvailable ? 50 : 40)
        } extra: { EmptyView() }
    }

    private var agents: some View {
        Group { agentsPage }
            .onAppear {
                agentGrid?.update(connected: Set(AgentID.allCases.filter { model.isAgentWatched($0.rawValue) }))
            }
    }

    @ViewBuilder private var agentsPage: some View {
        let grid = agentGrid ?? WelcomeAgentGrid(detected: [], connected: [])
        if grid.hasNoAgents {
            WelcomePage(
                step: step,
                titleTop: 352,
                title: "Connect your agents",
                sentence: "Snoozy didn't find any coding agents yet. Once you install one, connect it in Settings → Agents.",
                primary: "Continue",
                back: { go(to: step.previous) },
                primaryAction: { go(to: step.next) }
            ) {
                WelcomeHero(render: .avatar(model.look, .asleep), width: 230, top: 90)
            } extra: { EmptyView() }
        } else {
            WelcomePage(
                step: step,
                titleTop: 352,
                title: "Connect your agents",
                sentence: "Click the agents you use. Snoozy adds small hooks so it knows when they work. It never reads your prompts.",
                primary: grid.primaryTitle,
                back: { go(to: step.previous) },
                primaryAction: {
                    for id in grid.toConnect {
                        model.setAgent(id.rawValue, watched: true)
                    }
                    go(to: step.next)
                }
            ) {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                    ForEach(grid.tiles, id: \.agent) { tile in
                        agentTile(tile)
                    }
                }
                .frame(width: 500)
                .padding(.top, 50)
            } extra: { EmptyView() }
        }
    }

    private func agentTile(_ tile: WelcomeAgentGrid.Tile) -> some View {
        let isCodex = tile.agent == .codex
        return AgentTile(
            agent: tile.agent,
            isSelected: tile.isSelected,
            info: isCodex && tile.isFound
                ? "Codex asks you to trust Snoozy's hooks. Next time you open Codex, choose Trust."
                : nil,
            isFound: tile.isFound,
            action: { agentGrid?.toggle(tile.agent) }
        ) {
            if tile.isConnected {
                Text("Connected")
            } else if isCodex {
                Text("Trust once in Codex")
            }
        }
    }

    private func loadAgents() {
        guard agentGrid == nil else { return }
        let home = FileManager.default.homeDirectoryForCurrentUser
        let environment = ProcessInfo.processInfo.environment
        let targets = Dictionary(uniqueKeysWithValues: AgentID.allCases.map {
            ($0, LetItBrewAppModel.configuredTarget(agent: $0, home: home, environment: environment))
        })
        let detected = WelcomeAgents.detected(targets: targets) { url in
            var isDirectory: ObjCBool = false
            return FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory)
                && isDirectory.boolValue
        }
        agentGrid = WelcomeAgentGrid(
            detected: detected,
            connected: Set(AgentID.allCases.filter { model.isAgentWatched($0.rawValue) })
        )
    }

    private var liveClosedLidStatus: WelcomeClosedLidStatus {
        WelcomeClosedLidStatus.resolve(
            closedLidEnabled: model.keepWorkingWithLidClosed,
            recoveryState: model.daemonRecoveryState
        )
    }

    private var closedLid: some View {
        let live = liveClosedLidStatus
        let status = live.state == .checking ? settledClosedLidStatus ?? live : live
        return Group {
            if status.showsLoginItemsGuide(afterWaiting: sawApprovalWait) {
                loginItemsGuide(status)
            } else {
                turnOnClosedLid(status)
            }
        }
        .onChange(of: live, initial: true) { _, live in
            if live.state != .checking { settledClosedLidStatus = live }
            guard live.state == .waitingForApproval else { return }
            sawApprovalWait = true
            if turnOnPressed, !openedLoginItems {
                openedLoginItems = true
                model.openLoginItemSettings()
            }
        }
        .task {
            model.refreshBackgroundHelper()
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(3))
                if liveClosedLidStatus.state == .waitingForApproval {
                    model.refreshBackgroundHelper()
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(
            for: NSApplication.didBecomeActiveNotification
        )) { _ in
            model.refreshBackgroundHelper()
        }
    }

    private func turnOnClosedLid(_ status: WelcomeClosedLidStatus) -> some View {
        WelcomePage(
            step: step,
            titleTop: 236,
            title: "Keep working with the lid closed",
            sentence: "Close your MacBook and your agents keep going. Turn it on and Snoozy opens the one switch macOS needs.",
            primary: primaryTitle(status),
            primaryEnabled: status.state != .checking,
            primaryHelp: status.action == .openSystemSettings ? LoginItemsWording.current.openingHint : "",
            link: status.state == .allowed ? nil : "Skip for now",
            back: { go(to: step.previous) },
            primaryAction: { performPrimary(status) },
            linkAction: { go(to: step.next) }
        ) {
            SnoozyRenderImage(.closedLidScene)
                .frame(width: 330, height: 220)
                .padding(.top, 30)
        } extra: {
            VStack(spacing: 8) {
                closedLidRow(status)
                if status.state == .problem {
                    Text(status.detail)
                        .font(.system(size: 12))
                        .foregroundStyle(SnoozyColors.secondaryText)
                }
                if let message = model.loginItemMessage {
                    Text(message)
                        .font(.system(size: 11))
                        .foregroundStyle(SnoozyColors.orange)
                }
            }
            .padding(.top, 12)
        }
    }

    private func closedLidRow(_ status: WelcomeClosedLidStatus) -> some View {
        HStack(spacing: 10) {
            Group {
                if status.state == .checking {
                    ProgressView().controlSize(.mini)
                } else {
                    StatusDot(color: statusColour(status.state))
                }
            }
            .frame(width: 12)
            (Text("Closed-lid service").fontWeight(.semibold).foregroundStyle(SnoozyColors.ink)
                + Text(" · \(status.label)").foregroundStyle(SnoozyColors.secondaryText))
                .font(.system(size: 13))
                .lineLimit(1)
                .accessibilityLabel("Closed-lid service: \(status.label)")
            Spacer(minLength: 8)
            Toggle(isOn: Binding(
                get: { model.launchAtLogin },
                set: { model.setLaunchAtLogin($0) }
            )) {
                Text("Open at login")
                    .font(.system(size: 12.5))
                    .foregroundStyle(SnoozyColors.secondaryText)
            }
            .toggleStyle(.switch)
            .controlSize(.mini)
            .tint(SnoozyColors.navy)
            .disabled(model.loginItemUpdateInProgress)
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 14)
        .frame(maxWidth: 440)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(WelcomeStyle.rowFill))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(WelcomeStyle.rowBorder))
        .multilineTextAlignment(.leading)
    }

    private func loginItemsGuide(_ status: WelcomeClosedLidStatus) -> some View {
        let allowed = status.state == .allowed
        let wording = LoginItemsWording.current
        return WelcomePage(
            step: step,
            titleTop: 252,
            title: "One switch in System Settings",
            titleSize: 24,
            sentence: "macOS lets only you approve background services, so Snoozy shows you exactly where.",
            sentenceIsNote: true,
            primary: allowed ? "Continue" : (openedLoginItems ? "Open Login Items again" : "Open Login Items"),
            primaryHelp: allowed ? "" : wording.openingHint,
            link: allowed ? nil : "Skip for now",
            back: { go(to: step.previous) },
            primaryAction: {
                if allowed {
                    go(to: step.next)
                } else {
                    openedLoginItems = true
                    model.openLoginItemSettings()
                }
            },
            linkAction: { go(to: step.next) }
        ) {
            LoginItemsDrawing(isOn: allowed, wording: wording)
                .overlay(alignment: .bottomTrailing) {
                    if !allowed {
                        Text("Turn this on")
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundStyle(WelcomeStyle.pillInk)
                            .padding(.vertical, 5)
                            .padding(.horizontal, 10)
                            .background(Capsule().fill(SnoozyColors.moon))
                            .offset(x: -26, y: 14)
                            .accessibilityHidden(true)
                    }
                }
                .padding(.top, 60)
        } extra: {
            VStack(alignment: .leading, spacing: 7) {
                guideStep(1, openedLoginItems ? wording.openedPane : "Click Open Login Items below.")
                guideStep(2, "\(wording.turnOnStep) \(wording.authenticationHint)")
                guideStep(3, "Come back. This page ticks itself when it sees the switch.")
                if allowed {
                    closedLidRow(status)
                        .padding(.top, 4)
                } else {
                    HStack(spacing: 8) {
                        StatusDot(color: WelcomeStyle.waitingDot)
                        Text("Waiting for the switch…")
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(SnoozyColors.ink)
                    .padding(.top, 4)
                    .accessibilityElement(children: .combine)
                }
            }
            .multilineTextAlignment(.leading)
            .frame(width: 420, alignment: .leading)
            .padding(.top, 20)
        }
    }

    private func guideStep(_ number: Int, _ text: String) -> some View {
        (Text("\(number). ").fontWeight(.bold).foregroundStyle(SnoozyColors.ink)
            + Text(text).foregroundStyle(WelcomeStyle.bodyText))
            .font(.system(size: 13))
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func statusColour(_ state: WelcomeClosedLidStatus.State) -> Color {
        switch state {
        case .allowed: WelcomeStyle.allowedTint
        case .waitingForApproval, .notSetUp: WelcomeStyle.waitingDot
        case .problem: SnoozyColors.orange
        case .checking: SnoozyColors.secondaryText
        }
    }

    private func primaryTitle(_ status: WelcomeClosedLidStatus) -> String {
        switch status.action {
        case .turnOn: "Turn On"
        case .openSystemSettings: "Open Login Items"
        case .tryAgain: "Try Again"
        case nil: status.state == .checking ? "Checking…" : "Continue"
        }
    }

    private func performPrimary(_ status: WelcomeClosedLidStatus) {
        switch status.action {
        case .turnOn:
            turnOnPressed = true
            settledClosedLidStatus = nil
            model.turnOnClosedLidService()
        case .openSystemSettings:
            model.openLoginItemSettings()
        case .tryAgain:
            model.retryDaemonConnection()
        case nil:
            go(to: step.next)
        }
    }

    private var done: some View {
        WelcomePage(
            step: step,
            titleTop: 272,
            title: "Snoozy is on watch.",
            sentence: "It wakes up when an agent starts working and naps when they're done. Click Snoozy any time to see your agents or keep your Mac awake on purpose.",
            primary: "Done",
            back: { go(to: step.previous) },
            primaryAction: finish
        ) {
            WelcomeHero(render: .avatar(model.look, .awake), width: 210, top: 40)
        } extra: {
            Text("Alerts and the snoozy terminal command are in Settings.")
                .font(.system(size: 12))
                .foregroundStyle(SnoozyColors.secondaryText)
                .padding(.top, 28)
        }
    }
}

private struct LoginItemsDrawing: View {
    let isOn: Bool
    let wording: LoginItemsWording

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                ForEach([0xFF5F57, 0xFEBC2E, 0x28C840] as [UInt32], id: \.self) { colour in
                    Circle()
                        .fill(SnoozyColors.dynamic(light: colour, dark: colour))
                        .frame(width: 9, height: 9)
                }
                Text(wording.pane)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(WelcomeStyle.drawingTitle)
                    .padding(.leading, 6)
            }
            .padding(.leading, 10)
            .frame(maxWidth: .infinity, minHeight: 28, maxHeight: 28, alignment: .leading)
            .background(WelcomeStyle.drawingBar)

            if let section = wording.section {
                Text(section)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(WelcomeStyle.drawingLabel)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
            } else {
                Spacer(minLength: 0)
            }

            HStack(spacing: 8) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 22, height: 22)
                Text("Snoozy")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(WelcomeStyle.drawingText)
                Spacer()
                DrawnSwitch(isOn: isOn)
                    .padding(5)
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(SnoozyColors.moon, lineWidth: 2.5)
                    )
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(WelcomeStyle.drawingRow)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(WelcomeStyle.drawingRowBorder, lineWidth: 0.5)
            )
            .padding(.horizontal, 12)

            Spacer(minLength: 0)
        }
        .frame(width: 500, height: 118)
        .background(WelcomeStyle.drawingWindow)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(WelcomeStyle.drawingRowBorder, lineWidth: 0.5)
        )
        .shadow(color: WelcomeStyle.heroShadow.opacity(0.8), radius: 10, y: 8)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(wording.spokenGuide)
    }
}

private struct DrawnSwitch: View {
    let isOn: Bool

    var body: some View {
        Capsule()
            .fill(isOn ? SnoozyColors.navy : WelcomeStyle.drawingSwitchOff)
            .frame(width: 32, height: 19)
            .overlay(alignment: isOn ? .trailing : .leading) {
                Circle()
                    .fill(.white)
                    .frame(width: 15, height: 15)
                    .shadow(color: .black.opacity(0.25), radius: 1, y: 1)
                    .padding(2)
            }
    }
}

struct MoveToApplicationsView: View {
    let plan: MoveToApplicationsPlan
    let operations: any MoveToApplicationsOperations

    private enum Phase: Equatable {
        case ready
        case askToReplace
        case working(MoveToApplicationsStage)
        case failed(String, reopens: Bool)
    }

    @State private var phase = Phase.ready
    @State private var busy = false
    @State private var replaceConfirmed = false

    var body: some View {
        switch plan.screen {
        case .moveFromDiskImage: oneClickMove
        case .dragToApplications: dragToApplications
        }
    }

    private var oneClickMove: some View {
        WelcomePage(
            step: nil,
            titleTop: 250,
            title: "Move Snoozy to Applications",
            sentence: "You opened Snoozy from the disk image. It needs to live in Applications to start at login and run the closed-lid service.",
            primary: primaryTitle,
            primaryEnabled: !busy,
            link: busy ? nil : (phase == .askToReplace ? "Cancel" : "Quit"),
            primaryAction: {
                if phase == .askToReplace { replaceConfirmed = true }
                move()
            },
            linkAction: {
                if phase == .askToReplace {
                    phase = .ready
                } else {
                    NSApp.terminate(nil)
                }
            }
        ) {
            WelcomeHero(render: .avatar(.nightcap, .asleep), width: 190, top: 44, shadow: false)
        } extra: {
            note
                .frame(width: 460)
                .padding(.top, 34)
        }
    }

    @ViewBuilder private var note: some View {
        switch phase {
        case .ready:
            Text("Snoozy copies itself to Applications, ejects the disk image and reopens there. Welcome continues from the new copy.")
                .font(.system(size: 12))
                .lineSpacing(2)
                .foregroundStyle(SnoozyColors.secondaryText)
        case .askToReplace:
            Text("There's already a Snoozy in Applications. Replace it with this copy? The old one goes to the Trash.")
                .font(.system(size: 12.5, weight: .semibold))
                .lineSpacing(2)
                .foregroundStyle(SnoozyColors.ink)
        case .working(let stage):
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(stage == .copying ? "Copying Snoozy to Applications…" : "Opening Snoozy from Applications…")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(SnoozyColors.ink)
            }
            .accessibilityElement(children: .combine)
        case .failed(let message, _):
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(SnoozyColors.orange)
                Text(message)
                    .font(.system(size: 12.5))
                    .foregroundStyle(SnoozyColors.ink)
            }
            .accessibilityElement(children: .combine)
        }
    }

    private var retryOnlyReopens: Bool {
        if case .failed(_, reopens: true) = phase { return true }
        return false
    }

    private var primaryTitle: String {
        switch phase {
        case .askToReplace: "Replace"
        case .failed: "Try Again"
        case .ready, .working: "Move to Applications"
        }
    }

    private func move() {
        busy = true
        let plan = plan
        let operations = operations
        let replacingExisting = replaceConfirmed
        let reopens = retryOnlyReopens
        Task { @MainActor in
            defer { busy = false }
            do {
                let outcome = reopens
                    ? try await MoveToApplications.reopen(plan, operations: operations)
                    : try await MoveToApplications.run(
                        plan,
                        replacingExisting: replacingExisting,
                        operations: operations
                    ) { stage in
                        await MainActor.run { phase = .working(stage) }
                    }
                switch outcome {
                case .askToReplace:
                    phase = .askToReplace
                case .quitOtherCopyFirst:
                    phase = .failed(
                        "Snoozy is already running from Applications. Quit it from its menu, then try again.",
                        reopens: false
                    )
                case .opened:
                    NSApp.terminate(nil)
                }
            } catch let failure as MoveToApplicationsFailure {
                phase = .failed(failure.message, reopens: failure.stage == .opening)
            } catch {
                phase = .failed(MoveToApplicationsFailure(stage: .copying).message, reopens: false)
            }
        }
    }

    private var dragToApplications: some View {
        WelcomePage(
            step: nil,
            titleTop: 250,
            title: "Drag Snoozy to Applications first",
            sentence: "Snoozy needs to run from your Applications folder. Quit, drag Snoozy to Applications, then open it from there.",
            primary: "Quit Snoozy",
            primaryAction: { NSApp.terminate(nil) }
        ) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .interpolation(.high)
                .frame(width: 180, height: 180)
                .padding(.top, 44)
                .accessibilityHidden(true)
        } extra: { EmptyView() }
    }
}
