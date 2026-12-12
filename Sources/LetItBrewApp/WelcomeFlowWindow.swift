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
    static let sideInset: CGFloat = 48

    static let title = SnoozyColors.dynamic(light: 0x1B2350, dark: 0xFCFCFF)
    static let copy = SnoozyColors.dynamic(light: 0x323B68, dark: 0xF1F4FF)
    static let note = SnoozyColors.dynamic(light: 0x45527E, dark: 0xEEF1FF)
    static let link = SnoozyColors.dynamic(light: 0x303A6A, dark: 0x10152E)
    static let otherStep = SnoozyColors.dynamic(light: 0x1B2350, dark: 0x1B2350, lightAlpha: 0x3D / 255, darkAlpha: 0x3D / 255)
    static let backFill = SnoozyColors.dynamic(light: 0xFFFFFF, dark: 0xFFFFFF, lightAlpha: 0xCF / 255, darkAlpha: 0xCF / 255)
    static let backShadow = SnoozyColors.dynamic(light: 0x141C4B, dark: 0x141C4B, lightAlpha: 0x12 / 255, darkAlpha: 0x12 / 255)
    static let heroShadow = SnoozyColors.dynamic(light: 0x141F4D, dark: 0x141F4D, lightAlpha: 0x26 / 255, darkAlpha: 0x26 / 255)

    static let idleDot = SnoozyColors.dynamic(light: 0x8993A8, dark: 0x8993A8)
    static let waitingDotRim = SnoozyColors.dynamic(light: 0xAF8613, dark: 0xAF8613, lightAlpha: 0x4D / 255, darkAlpha: 0x4D / 255)

    static let tickRim = SnoozyColors.dynamic(light: 0xF9F9FF, dark: 0xF9F9FF)
    static let tickShadow = SnoozyColors.dynamic(light: 0x0B1434, dark: 0x0B1434, lightAlpha: 0x40 / 255, darkAlpha: 0x40 / 255)

    static let drawing = SnoozyColors.dynamic(light: 0xF9FAFC, dark: 0x242933)
    static let drawingBar = SnoozyColors.dynamic(light: 0x1B2350, dark: 0xFFFFFF, lightAlpha: 0x0D / 255, darkAlpha: 0x0D / 255)
    static let drawingLight = SnoozyColors.dynamic(light: 0x98A0B8, dark: 0x98A0B8, lightAlpha: 0x77 / 255, darkAlpha: 0x77 / 255)
    static let drawingShadow = SnoozyColors.dynamic(light: 0x17204A, dark: 0x17204A, lightAlpha: 0x24 / 255, darkAlpha: 0x24 / 255)
    static let drawingRow = SnoozyColors.dynamic(light: 0xFFF4CA, dark: 0x514733)
    static let drawingPrompt = SnoozyColors.dynamic(light: 0x523C00, dark: 0xFFF4D0)
    static let drawingRing = SnoozyColors.dynamic(light: 0xE6B12E, dark: 0xE6B12E)
}

private struct WelcomeTextStyle {
    let size: CGFloat
    var weight = Font.Weight.regular
    var tracking: CGFloat = 0
    let lineHeight: CGFloat
    let naturalLineHeight: CGFloat

    static let title = WelcomeTextStyle(size: 26, weight: .bold, tracking: -0.65, lineHeight: 33, naturalLineHeight: 30)
    static let helloTitle = WelcomeTextStyle(size: 32, weight: .bold, tracking: -0.9, lineHeight: 38, naturalLineHeight: 38)
    static let copy = WelcomeTextStyle(size: 14, lineHeight: 21, naturalLineHeight: 17)
    static let helloCopy = WelcomeTextStyle(size: 15, lineHeight: 23, naturalLineHeight: 19)
    static let note = WelcomeTextStyle(size: 12.5, lineHeight: 18, naturalLineHeight: 15)
    static let alert = WelcomeTextStyle(size: 12, lineHeight: 16, naturalLineHeight: 15)
    static let guide = WelcomeTextStyle(size: 13, lineHeight: 19, naturalLineHeight: 16)
}

private extension View {
    func welcomeText(_ style: WelcomeTextStyle) -> some View {
        let leading = style.lineHeight - style.naturalLineHeight
        return font(.system(size: style.size, weight: style.weight))
            .tracking(style.tracking)
            .lineSpacing(leading)
            .padding(.vertical, leading / 2)
    }

    func onPillowSky(_ scene: PillowSky.Scene) -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(PillowSky(scene: scene))
            .ignoresSafeArea()
    }
}

private struct WelcomePage<Hero: View, Extra: View>: View {
    let step: WelcomeStep?
    let titleTop: CGFloat
    let title: String
    var titleStyle = WelcomeTextStyle.title
    var sentence: String?
    var sentenceStyle = WelcomeTextStyle.copy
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
        ZStack(alignment: .top) {
            hero

            VStack(spacing: 0) {
                Group {
                    Text(title)
                        .welcomeText(titleStyle)
                        .foregroundStyle(WelcomeStyle.title)
                        .accessibilityAddTraits(.isHeader)
                    if let sentence {
                        Text(sentence)
                            .welcomeText(sentenceStyle)
                            .foregroundStyle(WelcomeStyle.copy)
                            .padding(.top, 9)
                    }
                }
                .padding(.horizontal, WelcomeStyle.sideInset)
                extra
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, titleTop)

            VStack(spacing: 4) {
                Button(primary, action: primaryAction)
                    .buttonStyle(SnoozyButtonStyle(kind: .welcome))
                    .frame(width: 260)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!primaryEnabled)
                    .help(primaryHelp)

                if let link, let linkAction {
                    Button(link, action: linkAction)
                        .buttonStyle(WelcomeLinkStyle())
                }
            }
            .padding(.top, 476)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .overlay(alignment: .bottom) {
            if let step {
                StepDots(current: step)
                    .padding(.bottom, 18)
            }
        }
        .overlay(alignment: .topLeading) {
            if let back {
                Button(action: back) {
                    Image(systemName: "chevron.left")
                }
                .buttonStyle(WelcomeBackStyle())
                .keyboardShortcut(.cancelAction)
                .accessibilityLabel("Back")
                .padding(.top, 44)
                .padding(.leading, 20)
            }
        }
    }
}

private struct WelcomeLinkStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12.5, weight: .medium))
            .foregroundStyle(WelcomeStyle.link)
            .padding(.horizontal, 12)
            .frame(height: 28)
            .opacity(configuration.isPressed ? 0.75 : 1)
            .modifier(SnoozyFocusRing(shape: Capsule(), color: SnoozyColors.navy))
            .contentShape(Capsule())
    }
}

private struct WelcomeBackStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(SnoozyColors.navy)
            .frame(width: 30, height: 30)
            .background(Circle().fill(WelcomeStyle.backFill).shadow(color: WelcomeStyle.backShadow, radius: 1.5, y: 1))
            .opacity(configuration.isPressed ? 0.75 : 1)
            .modifier(SnoozyFocusRing(shape: Circle()))
            .contentShape(Circle())
    }
}

private struct StepDots: View {
    let current: WelcomeStep

    var body: some View {
        HStack(spacing: 6) {
            ForEach(WelcomeStep.allCases, id: \.self) { step in
                Capsule()
                    .fill(step == current ? SnoozyColors.navy : WelcomeStyle.otherStep)
                    .frame(width: step == current ? 18 : 6, height: 6)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Step \(current.number) of \(WelcomeStep.count)")
    }
}

private struct WelcomeHero: View {
    let render: SnoozyRender
    var size: CGSize
    let top: CGFloat

    init(render: SnoozyRender, side: CGFloat, top: CGFloat) {
        self.init(render: render, size: CGSize(width: side, height: side), top: top)
    }

    init(render: SnoozyRender, size: CGSize, top: CGFloat) {
        self.render = render
        self.size = size
        self.top = top
    }

    var body: some View {
        SnoozyRenderImage(render)
            .frame(width: size.width, height: size.height)
            .heroShadow()
            .padding(.top, top)
    }
}

private extension View {
    func heroShadow() -> some View {
        shadow(color: WelcomeStyle.heroShadow, radius: 10, y: 12)
    }
}

private struct WelcomeInstructions: View {
    let steps: [String]
    let style: WelcomeTextStyle
    let rowSpacing: CGFloat

    var body: some View {
        Grid(alignment: .topLeading, horizontalSpacing: 8, verticalSpacing: rowSpacing) {
            ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                GridRow {
                    Text("\(index + 1).")
                        .fontWeight(.semibold)
                        .welcomeText(style)
                        .foregroundStyle(WelcomeStyle.title)
                        .frame(width: 16, alignment: .trailing)
                    Text(step)
                        .welcomeText(style)
                        .foregroundStyle(WelcomeStyle.copy)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .multilineTextAlignment(.leading)
    }
}

private struct WelcomeNotice: View {
    let symbol: String
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 12.5, weight: .medium))
                .accessibilityHidden(true)
            Text(text)
                .welcomeText(.note)
        }
        .foregroundStyle(WelcomeStyle.note)
        .padding(.horizontal, WelcomeStyle.sideInset)
        .accessibilityElement(children: .combine)
    }
}

private struct WelcomeDot: View {
    let color: Color
    var rim = Color.clear

    var body: some View {
        Circle()
            .fill(color)
            .overlay(Circle().strokeBorder(rim, lineWidth: 0.5))
            .frame(width: 7, height: 7)
            .accessibilityHidden(true)
    }

    static let waiting = WelcomeDot(color: SnoozyColors.moon, rim: WelcomeStyle.waitingDotRim)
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
        ZStack {
            page
                .id(step)
                .transition(reduceMotion ? .identity : .opacity)
        }
        .onPillowSky(sky)
        .onAppear {
            saveStep(step)
            loadAgents()
        }
    }

    private var sky: PillowSky.Scene {
        switch step {
        case .hello, .done: .starry
        case .lookAndPlacement: .quiet
        case .agents: grid.hasNoAgents ? .starry : .quiet
        case .closedLid: showsLoginItemsGuide ? .quiet : .moonless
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
            titleTop: 291,
            title: "Meet Snoozy.",
            titleStyle: .helloTitle,
            sentence: "Snoozy keeps your Mac awake while your agents work,\nand lets it sleep when they're done working.\nEven with the lid closed.",
            sentenceStyle: .helloCopy,
            primary: "Get Started",
            primaryAction: { go(to: step.next) }
        ) {
            WelcomeHero(render: .avatar(model.look, .awake), side: 240, top: 42)
        } extra: { EmptyView() }
    }

    private var lookAndPlacement: some View {
        WelcomePage(
            step: step,
            titleTop: 38,
            title: "Pick your Snoozy Avatar",
            sentence: "Click Snoozy to see your agents, pause it or keep your Mac awake.\nYou can change both choices later in Settings.",
            primary: "Continue",
            back: { go(to: step.previous) },
            primaryAction: { go(to: step.next) }
        ) { EmptyView() } extra: {
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    ForEach(SnoozyLook.allCases, id: \.self) { look in
                        AvatarTile(look: look, isSelected: look == model.look) { model.look = look }
                    }
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel("Avatar")
                Text("Show Snoozy in")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(WelcomeStyle.title)
                    .frame(height: 18)
                    .padding(.top, 19)
                    .padding(.bottom, 9)
                HStack(spacing: 10) {
                    ForEach([SnoozyHome.notch, .menuBar], id: \.self) { home in
                        let isUnavailable = home == .notch && !model.notchAvailable && model.snoozyHome == .menuBar
                        PlacementTile(home: home, look: model.look, isSelected: home == model.snoozyHome) {
                            model.snoozyHome = home
                        }
                        .disabled(isUnavailable)
                        .opacity(isUnavailable ? 0.5 : 1)
                    }
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel("Show Snoozy in")
                if !model.notchAvailable {
                    Text("Only on a Mac with a notch, while its built-in screen is on.")
                        .welcomeText(.alert)
                        .foregroundStyle(WelcomeStyle.note)
                        .padding(.top, 8)
                }
            }
            .padding(.top, 17)
        }
    }

    private var agents: some View {
        Group { agentsPage }
            .onAppear {
                agentGrid?.update(connected: Set(AgentID.allCases.filter { model.isAgentWatched($0.rawValue) }))
            }
    }

    private var grid: WelcomeAgentGrid {
        agentGrid ?? WelcomeAgentGrid(detected: [], connected: [])
    }

    @ViewBuilder private var agentsPage: some View {
        let grid = grid
        if grid.hasNoAgents {
            WelcomePage(
                step: step,
                titleTop: 293,
                title: "No agents found yet",
                sentence: "After you install an agent, open Settings → Agents\nto connect it to Snoozy.",
                primary: "Continue",
                back: { go(to: step.previous) },
                primaryAction: { go(to: step.next) }
            ) {
                WelcomeHero(render: .avatar(model.look, .asleep), side: 230, top: 54)
            } extra: { EmptyView() }
        } else {
            WelcomePage(
                step: step,
                titleTop: 38,
                title: "Connect your agents",
                sentence: "Select the agents you use. Snoozy adds small hooks to detect\nwhen they work. It never reads your prompts.",
                primary: grid.primaryTitle,
                back: { go(to: step.previous) },
                primaryAction: {
                    for id in grid.toConnect {
                        model.setAgent(id.rawValue, watched: true)
                    }
                    go(to: step.next)
                }
            ) { EmptyView() } extra: {
                AgentShelf(items: grid.shelf) { agentGrid?.toggle($0.agent) }
                    .padding(.top, 32)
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

    private var shownClosedLidStatus: WelcomeClosedLidStatus {
        let live = liveClosedLidStatus
        return live.state == .checking ? settledClosedLidStatus ?? live : live
    }

    private var showsLoginItemsGuide: Bool {
        shownClosedLidStatus.showsLoginItemsGuide(afterWaiting: sawApprovalWait)
    }

    private var closedLid: some View {
        let live = liveClosedLidStatus
        let status = shownClosedLidStatus
        return Group {
            if showsLoginItemsGuide {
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
        let heroHeight: CGFloat = model.loginItemMessage == nil ? 208 : 160
        return WelcomePage(
            step: step,
            titleTop: heroHeight + 40,
            title: "Keep working with the lid closed",
            sentence: status.lead,
            primary: status.primaryTitle,
            primaryEnabled: status.state != .checking,
            primaryHelp: status.action == .openSystemSettings ? LoginItemsWording.current.openingHint : "",
            link: status.state == .allowed ? nil : "Skip for now",
            back: { go(to: step.previous) },
            primaryAction: { performPrimary(status) },
            linkAction: { go(to: step.next) }
        ) {
            WelcomeHero(render: .closedLidScene, size: CGSize(width: heroHeight * 1.5, height: heroHeight), top: 28)
        } extra: {
            closedLidPanel(status)
        }
    }

    private func closedLidPanel(_ status: WelcomeClosedLidStatus) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 7) {
                statusMark(status.state)
                Text("Closed-lid service")
                    .fontWeight(.semibold)
                    .foregroundStyle(SnoozyColors.ink)
                Spacer(minLength: 8)
                Text(status.label)
                    .foregroundStyle(SnoozyColors.secondaryText)
            }
            .frame(height: 36)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Closed-lid service: \(status.label)")
            if status.state == .problem {
                panelExplanation(status.detail)
            }
            SnoozyColors.edge
                .frame(height: 0.5)
                .accessibilityHidden(true)
            HStack(spacing: 7) {
                Text("Open at login")
                    .foregroundStyle(SnoozyColors.ink)
                    .accessibilityHidden(true)
                Spacer(minLength: 8)
                Toggle("Open at login", isOn: Binding(
                    get: { model.launchAtLogin },
                    set: { model.setLaunchAtLogin($0) }
                ))
                .toggleStyle(SnoozySwitchStyle())
                .disabled(model.loginItemUpdateInProgress)
            }
            .frame(height: 36)
            if let message = model.loginItemMessage {
                panelExplanation(message)
            }
        }
        .font(.system(size: 13))
        .padding(.horizontal, 14)
        .frame(width: 440)
        .tileBackground(isSelected: false, variant: .welcome)
        .padding(.top, 16)
    }

    private func panelExplanation(_ text: String) -> some View {
        Text(text)
            .welcomeText(.alert)
            .foregroundStyle(SnoozyColors.secondaryText)
            .multilineTextAlignment(.leading)
            .lineLimit(2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, 8)
    }

    @ViewBuilder private func statusMark(_ state: WelcomeClosedLidStatus.State) -> some View {
        switch state {
        case .allowed: WelcomeDot(color: SnoozyColors.connected)
        case .waitingForApproval, .notSetUp: WelcomeDot.waiting
        case .checking: WelcomeDot(color: WelcomeStyle.idleDot)
        case .problem:
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(SnoozyColors.ink)
        }
    }

    private func loginItemsGuide(_ status: WelcomeClosedLidStatus) -> some View {
        let allowed = status.state == .allowed
        let wording = LoginItemsWording.current
        let drawingTop: CGFloat = allowed && model.loginItemMessage != nil ? 44 : 61
        return WelcomePage(
            step: step,
            titleTop: drawingTop + 144,
            title: "Allow Snoozy in System Settings",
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
                .padding(.top, drawingTop)
        } extra: {
            WelcomeInstructions(steps: wording.welcomeSteps(opened: openedLoginItems), style: .guide, rowSpacing: 10)
                .frame(width: 414, alignment: .leading)
                .padding(.top, 18)
            if allowed {
                closedLidPanel(status)
            } else {
                HStack(spacing: 8) {
                    WelcomeDot.waiting
                    Text("Waiting for the switch…")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(WelcomeStyle.title)
                }
                .padding(.top, 19)
                .accessibilityElement(children: .combine)
            }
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
            titleTop: 290,
            title: "Snoozy is active",
            sentence: "Click Snoozy to see your agents or keep your Mac awake.\nWhen the work ends, your Mac can sleep.",
            primary: "Done",
            back: { go(to: step.previous) },
            primaryAction: finish
        ) {
            WelcomeHero(render: .avatar(model.look, .awake), side: 210, top: 60)
                .overlay(alignment: .topLeading) {
                    Image(systemName: "checkmark")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 41, height: 41)
                        .background(Circle().fill(SnoozyColors.navy))
                        .background(
                            Circle()
                                .inset(by: -3)
                                .fill(WelcomeStyle.tickRim)
                                .shadow(color: WelcomeStyle.tickShadow, radius: 7, y: 5)
                        )
                        .offset(x: 156, y: 218)
                        .accessibilityHidden(true)
                }
        } extra: {
            Text("Find alerts and the \(Text("snoozy").font(.system(size: 12, design: .monospaced))) command in Settings.")
                .welcomeText(.note)
                .foregroundStyle(WelcomeStyle.note)
                .padding(.top, 20)
        }
    }
}

private struct LoginItemsDrawing: View {
    let isOn: Bool
    let wording: LoginItemsWording

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 13, style: .continuous)
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 5) {
                ForEach(0..<3, id: \.self) { _ in
                    Circle()
                        .fill(WelcomeStyle.drawingLight)
                        .frame(width: 9, height: 9)
                }
                Text(wording.pane)
                    .font(.system(size: 12, weight: .semibold))
                    .padding(.leading, 6)
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 31, maxHeight: 31, alignment: .leading)
            .background(WelcomeStyle.drawingBar)

            VStack(alignment: .leading, spacing: 6) {
                if let section = wording.section {
                    Text(section)
                        .font(.system(size: 12, weight: .semibold))
                        .frame(height: 16)
                        .padding(.leading, 2)
                }
                snoozyRow
            }
            .padding(.horizontal, 12)
            .padding(.bottom, wording.section == nil ? 0 : 12)
            .frame(maxHeight: .infinity, alignment: wording.section == nil ? .center : .bottom)
        }
        .foregroundStyle(SnoozyColors.ink)
        .frame(width: 468, height: 120)
        .background(WelcomeStyle.drawing)
        .clipShape(shape)
        .overlay(shape.strokeBorder(SnoozyColors.edge, lineWidth: 0.5))
        .background(shape.fill(WelcomeStyle.drawing).shadow(color: WelcomeStyle.drawingShadow, radius: 12, y: 8))
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(wording.spokenGuide)
    }

    private var snoozyRow: some View {
        HStack(spacing: 8) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .interpolation(.high)
                .frame(width: 27, height: 27)
            Text("Snoozy")
                .font(.system(size: 13, weight: .semibold))
            Spacer(minLength: 8)
            if !isOn {
                HStack(spacing: 8) {
                    Text("Turn this on")
                        .font(.system(size: 12, weight: .semibold))
                    PromptArrow()
                        .stroke(style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                        .frame(width: 32, height: 12)
                }
                .foregroundStyle(WelcomeStyle.drawingPrompt)
                .padding(.trailing, 7)
            }
            DrawnSwitch(isOn: isOn)
                .overlay {
                    Capsule()
                        .strokeBorder(WelcomeStyle.drawingRing, lineWidth: 2)
                        .frame(width: 52, height: 30)
                }
        }
        .padding(.leading, 9)
        .padding(.trailing, 14)
        .frame(height: 44)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(WelcomeStyle.drawingRow))
    }
}

private struct PromptArrow: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 1, y: 6))
        path.addLine(to: CGPoint(x: 30, y: 6))
        path.move(to: CGPoint(x: 25, y: 1))
        path.addLine(to: CGPoint(x: 30, y: 6))
        path.addLine(to: CGPoint(x: 25, y: 11))
        return path
    }
}

private struct DrawnSwitch: View {
    let isOn: Bool

    var body: some View {
        Capsule()
            .fill(isOn ? SnoozyColors.accent : SnoozyColors.switchOff)
            .frame(width: 44, height: 20)
            .overlay(alignment: isOn ? .trailing : .leading) {
                Circle()
                    .fill(.white)
                    .shadow(color: .black.opacity(0.2), radius: 1.5, y: 1)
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
        Group {
            switch plan.screen {
            case .moveFromDiskImage: oneClickMove
            case .dragToApplications: dragToApplications
            }
        }
        .onPillowSky(.starry)
    }

    private var oneClickMove: some View {
        WelcomePage(
            step: nil,
            titleTop: 265,
            title: "Move Snoozy to Applications",
            sentence: "You opened Snoozy from a disk image. Move it to Applications\nto start at login and work with the lid closed.",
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
            WelcomeHero(render: .avatar(.nightcap, .asleep), side: 204, top: 44)
        } extra: {
            note
                .padding(.top, 20)
        }
    }

    @ViewBuilder private var note: some View {
        switch phase {
        case .ready:
            Text("Snoozy will copy itself, eject the disk image and reopen.\nYou can finish setup there.")
                .welcomeText(.note)
                .foregroundStyle(WelcomeStyle.note)
        case .askToReplace:
            Text("There's already a Snoozy in Applications. Replace it with this copy?\nThe old one goes to the Trash.")
                .fontWeight(.semibold)
                .welcomeText(.note)
                .foregroundStyle(WelcomeStyle.title)
        case .working(let stage):
            WelcomeNotice(
                symbol: "hourglass",
                text: stage == .copying ? "Copying Snoozy to Applications…" : "Opening Snoozy from Applications…"
            )
        case .failed(let message, _):
            WelcomeNotice(symbol: "exclamationmark.triangle", text: message)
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
            titleTop: 247,
            title: "Move Snoozy in Finder",
            primary: "Quit Snoozy",
            primaryAction: { NSApp.terminate(nil) }
        ) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .interpolation(.high)
                .frame(width: 160, height: 160)
                .heroShadow()
                .padding(.top, 61)
                .accessibilityHidden(true)
        } extra: {
            WelcomeInstructions(
                steps: ["Quit Snoozy.", "Drag Snoozy to Applications in Finder.", "Open Snoozy from Applications."],
                style: .copy,
                rowSpacing: 9
            )
            .padding(.top, 18)
        }
    }
}
