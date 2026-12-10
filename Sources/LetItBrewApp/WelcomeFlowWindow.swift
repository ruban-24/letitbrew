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
        show(MoveToApplicationsView())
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
            show(MoveToApplicationsView())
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
        window = nil
        if quitsWhenClosed {
            NSApp.terminate(nil)
        }
    }
}

enum WelcomeStyle {
    static let windowSize = NSSize(width: 640, height: 580)

    static let ink = dynamic(light: 0x1B2350, dark: 0xF3F1FF)
    static let mute = dynamic(light: 0x535B86, dark: 0xB7BCE0)
    static let button = dynamic(light: 0x1F2A66, dark: 0xF6D36B)
    static let buttonInk = dynamic(light: 0xFFFFFF, dark: 0x1B2350)
    static let card = dynamic(light: 0xFFFFFF, dark: 0xFFFFFF, lightAlpha: 0.75, darkAlpha: 0.07)
    static let line = dynamic(light: 0x1B2350, dark: 0xFFFFFF, lightAlpha: 0.12, darkAlpha: 0.12)
    static let skyTop = dynamic(light: 0xE9ECFF, dark: 0x0F1535)
    static let skyMiddle = dynamic(light: 0xF7F4FF, dark: 0x18204A)
    static let skyBottom = dynamic(light: 0xFFFAF0, dark: 0x241F45)

    static var background: LinearGradient {
        LinearGradient(
            stops: [
                .init(color: skyTop, location: 0),
                .init(color: skyMiddle, location: 0.58),
                .init(color: skyBottom, location: 1),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private static func dynamic(
        light: UInt32,
        dark: UInt32,
        lightAlpha: CGFloat = 1,
        darkAlpha: CGFloat = 1
    ) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            let hex = isDark ? dark : light
            return NSColor(
                srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: isDark ? darkAlpha : lightAlpha
            )
        })
    }
}

private struct WelcomePage<Hero: View, Extra: View>: View {
    let step: WelcomeStep?
    let title: String
    let sentence: String
    let primary: String
    var link: String?
    var back: (() -> Void)?
    let primaryAction: () -> Void
    var linkAction: (() -> Void)?
    @ViewBuilder let hero: Hero
    @ViewBuilder let extra: Extra

    var body: some View {
        VStack(spacing: 0) {
            hero
                .frame(height: 290)
                .frame(maxWidth: .infinity)

            VStack(spacing: 10) {
                Text(title)
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(WelcomeStyle.ink)
                    .accessibilityAddTraits(.isHeader)
                Text(sentence)
                    .font(.system(size: 14))
                    .foregroundStyle(WelcomeStyle.mute)
                    .frame(maxWidth: 420)
                extra
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 64)

            Spacer(minLength: 12)

            VStack(spacing: 12) {
                Button(action: primaryAction) {
                    Text(primary)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(WelcomeStyle.buttonInk)
                        .frame(width: 264, height: 40)
                        .background(Capsule().fill(WelcomeStyle.button))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.defaultAction)

                if let link, let linkAction {
                    Button(link, action: linkAction)
                        .buttonStyle(.plain)
                        .font(.system(size: 12.5))
                        .foregroundStyle(WelcomeStyle.mute)
                }

                if let step {
                    StepDots(current: step)
                }
            }
            .padding(.bottom, 26)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(WelcomeStyle.background)
        .overlay(alignment: .topLeading) {
            if let back {
                Button(action: back) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(WelcomeStyle.mute)
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(WelcomeStyle.card))
                        .overlay(Circle().strokeBorder(WelcomeStyle.line))
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.cancelAction)
                .accessibilityLabel("Back")
                .padding(.top, 40)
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
                    .fill(step == current ? WelcomeStyle.ink : WelcomeStyle.line)
                    .frame(width: step == current ? 22 : 7, height: 7)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Step \(current.number) of \(WelcomeStep.count)")
    }
}

private struct RobotPicture: View {
    let look: SnoozyLook
    let mood: SnoozyMood
    let size: CGFloat

    var body: some View {
        Group {
            if mood == .awake {
                AwakeLookPreview(look: look, size: size)
            } else {
                Image(nsImage: SnoozyImages.image(look: look, mood: mood, frame: 0, side: size, colour: true))
                    .frame(width: size, height: size)
            }
        }
        .accessibilityHidden(true)
    }
}

struct WelcomeFlowView: View {
    @EnvironmentObject private var model: LetItBrewAppModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var step: WelcomeStep
    @State private var listedAgents: [AgentID] = []
    @State private var checkedAgents: Set<String> = []
    @State private var agentsLoaded = false
    @State private var settledClosedLidStatus: WelcomeClosedLidStatus?

    let saveStep: (WelcomeStep) -> Void
    let finish: () -> Void

    init(start: WelcomeStep, saveStep: @escaping (WelcomeStep) -> Void, finish: @escaping () -> Void) {
        _step = State(initialValue: start)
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
            title: "Meet Snoozy.",
            sentence: "Snoozy stays awake while your coding agents work, and lets your Mac sleep the moment they’re done. Close the lid and they keep going.",
            primary: "Get Started",
            primaryAction: { go(to: step.next) }
        ) {
            RobotPicture(look: model.look, mood: .awake, size: 190)
        } extra: { EmptyView() }
    }

    private var lookAndPlacement: some View {
        WelcomePage(
            step: step,
            title: "Pick your Snoozy",
            sentence: "It sleeps when your agents are idle and wakes when they work. Choose one, and where it lives. You can change both in Settings.",
            primary: "Continue",
            back: { go(to: step.previous) },
            primaryAction: { go(to: step.next) }
        ) {
            VStack(spacing: 18) {
                SnoozyLookPicker(selection: $model.look, previewSize: 60)
                SnoozyHomePicker(
                    home: $model.snoozyHome,
                    notchAvailable: model.builtInDisplayHasNotch == true
                )
                .frame(width: 380)
            }
            .tint(WelcomeStyle.ink)
            .foregroundStyle(WelcomeStyle.ink)
            .padding(.horizontal, 90)
            .padding(.top, 50)
        } extra: { EmptyView() }
    }

    private var agents: some View {
        WelcomePage(
            step: step,
            title: "Connect your agents",
            sentence: listedAgents.isEmpty
                ? "Snoozy didn’t find any coding agents yet. Once you install one, connect it in Settings → Agents."
                : "Snoozy adds small hooks to each agent so it knows when they work. It never reads your prompts.",
            primary: listedAgents.isEmpty ? "Continue" : "Connect",
            back: { go(to: step.previous) },
            primaryAction: {
                for id in WelcomeAgents.toConnect(
                    listed: listedAgents,
                    checked: checkedAgents,
                    alreadyConnected: Set(listedAgents.map(\.rawValue).filter(model.isAgentWatched))
                ) {
                    model.setAgent(id, watched: true)
                }
                go(to: step.next)
            }
        ) {
            if listedAgents.isEmpty {
                RobotPicture(look: model.look, mood: .asleep, size: 150)
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(listedAgents, id: \.self) { agent in
                            agentRow(agent)
                            if agent != listedAgents.last {
                                Divider().overlay(WelcomeStyle.line)
                            }
                        }
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(width: 420)
                .frame(maxHeight: 230)
                .fixedSize(horizontal: false, vertical: true)
                .background(RoundedRectangle(cornerRadius: 12).fill(WelcomeStyle.card))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(WelcomeStyle.line))
                .padding(.top, 40)
            }
        } extra: {
            Text("Codex asks you to trust Snoozy’s hooks. Next time you open Codex, choose Trust.")
                .font(.system(size: 12))
                .foregroundStyle(WelcomeStyle.mute)
        }
    }

    private func agentRow(_ agent: AgentID) -> some View {
        Toggle(isOn: Binding(
            get: { checkedAgents.contains(agent.rawValue) },
            set: { isOn in
                if isOn {
                    checkedAgents.insert(agent.rawValue)
                } else {
                    checkedAgents.remove(agent.rawValue)
                }
            }
        )) {
            HStack {
                Text(agent.displayName)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(WelcomeStyle.ink)
                Spacer()
                if model.isAgentWatched(agent.rawValue) {
                    Text("Connected")
                        .font(.system(size: 12))
                        .foregroundStyle(WelcomeStyle.mute)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .toggleStyle(.checkbox)
        .tint(WelcomeStyle.button)
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
    }

    private func loadAgents() {
        guard !agentsLoaded else { return }
        agentsLoaded = true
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
        listedAgents = WelcomeAgents.listed(
            detected: detected,
            connected: Set(AgentID.allCases.map(\.rawValue).filter(model.isAgentWatched))
        )
        checkedAgents = Set(listedAgents.map(\.rawValue))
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
        return WelcomePage(
            step: step,
            title: "Keep working with the lid closed",
            sentence: "The closed-lid service keeps your agents running when you close your MacBook. macOS asks you to allow it once.",
            primary: "Continue",
            link: "Skip for now",
            back: { go(to: step.previous) },
            primaryAction: { go(to: step.next) },
            linkAction: { go(to: step.next) }
        ) {
            HStack(spacing: 30) {
                RobotPicture(look: model.look, mood: .awake, size: 120)
                closedLidCard(status)
            }
            .padding(.top, 30)
        } extra: { EmptyView() }
        .onChange(of: live, initial: true) { _, live in
            if live.state != .checking { settledClosedLidStatus = live }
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

    private func closedLidCard(_ status: WelcomeClosedLidStatus) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Closed-lid service")
                .font(.system(size: 13, weight: .semibold))
            HStack(spacing: 6) {
                if status.state == .checking {
                    ProgressView().controlSize(.mini)
                } else {
                    Circle()
                        .fill(statusColour(status.state))
                        .frame(width: 8, height: 8)
                }
                Text(status.label)
                    .font(.system(size: 12.5, weight: .semibold))
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Closed-lid service: \(status.label)")
            Text(status.detail)
                .font(.system(size: 12))
                .foregroundStyle(WelcomeStyle.mute)
                .fixedSize(horizontal: false, vertical: true)
            if let action = status.action {
                Button(actionTitle(action)) { perform(action) }
                    .controlSize(.regular)
            }
            Divider().overlay(WelcomeStyle.line)
            Toggle(isOn: Binding(
                get: { model.launchAtLogin },
                set: { model.setLaunchAtLogin($0) }
            )) {
                Text("Open Snoozy when you log in")
                    .font(.system(size: 12.5))
            }
            .toggleStyle(.switch)
            .controlSize(.small)
            .tint(WelcomeStyle.button)
            .disabled(model.loginItemUpdateInProgress)
            if let message = model.loginItemMessage {
                Text(message)
                    .font(.system(size: 11))
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .foregroundStyle(WelcomeStyle.ink)
        .padding(14)
        .frame(width: 270, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(WelcomeStyle.card))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(WelcomeStyle.line))
    }

    private func statusColour(_ state: WelcomeClosedLidStatus.State) -> Color {
        switch state {
        case .allowed: Color(red: 0.18, green: 0.70, blue: 0.35)
        case .waitingForApproval, .notSetUp: Color(red: 0.88, green: 0.63, blue: 0)
        case .problem: .red
        case .checking: .secondary
        }
    }

    private func actionTitle(_ action: WelcomeClosedLidStatus.Action) -> String {
        switch action {
        case .turnOn: "Turn On"
        case .openSystemSettings: "Open System Settings"
        case .tryAgain: "Try Again"
        }
    }

    private func perform(_ action: WelcomeClosedLidStatus.Action) {
        switch action {
        case .turnOn:
            if !model.keepWorkingWithLidClosed {
                model.setKeepWorkingWithLidClosed(true)
            }
            model.setUpDaemon()
        case .openSystemSettings:
            model.openLoginItemSettings()
        case .tryAgain:
            model.retryDaemonConnection()
        }
    }

    private var done: some View {
        let inNotch = model.snoozyPlacement == .notch
        return WelcomePage(
            step: step,
            title: inNotch ? "Snoozy is beside your notch." : "Snoozy is in your menu bar.",
            sentence: "It wakes up when an agent starts working and naps when they’re done. Click it to see your agents, or to keep your Mac awake on purpose.",
            primary: "Done",
            back: { go(to: step.previous) },
            primaryAction: finish
        ) {
            RobotPicture(look: model.look, mood: .asleep, size: 140)
        } extra: {
            Text("Alerts and the snoozy terminal command are in Settings.")
                .font(.system(size: 12))
                .foregroundStyle(WelcomeStyle.mute)
        }
    }
}

struct MoveToApplicationsView: View {
    var body: some View {
        WelcomePage(
            step: nil,
            title: "Drag Snoozy to Applications first",
            sentence: "Snoozy needs to run from your Applications folder. Quit, drag Snoozy to Applications, then open it from there.",
            primary: "Quit Snoozy",
            primaryAction: { NSApp.terminate(nil) }
        ) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .interpolation(.high)
                .frame(width: 180, height: 180)
                .accessibilityHidden(true)
        } extra: { EmptyView() }
    }
}
