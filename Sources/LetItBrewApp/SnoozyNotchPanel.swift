import AppKit
import Combine
import LetItBrewAppCore
import SwiftUI

struct BuiltInDisplayReading: Equatable {
    var isActive: Bool
    var hasNotch: Bool
    var isMain: Bool

    static let none = BuiltInDisplayReading(isActive: false, hasNotch: false, isMain: false)

    @MainActor
    static func current() -> BuiltInDisplayReading {
        guard let screen = NSScreen.builtIn else { return .none }
        return BuiltInDisplayReading(
            isActive: true,
            hasNotch: screen.notchEarGeometry != nil,
            isMain: screen.displayID == CGMainDisplayID()
        )
    }
}

private extension NSScreen {
    static var builtIn: NSScreen? {
        screens.first { CGDisplayIsBuiltin($0.displayID) != 0 }
    }

    var displayID: CGDirectDisplayID {
        deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID ?? 0
    }

    var notchEarGeometry: SnoozyNotchEarGeometry? {
        SnoozyNotchEarGeometry.resolve(
            screenFrame: frame,
            topInset: safeAreaInsets.top,
            auxiliaryTopLeftMaxX: auxiliaryTopLeftArea?.maxX,
            auxiliaryTopRightMinX: auxiliaryTopRightArea?.minX
        )
    }
}

private final class NotchIslandPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class SnoozyNotchPanel {
    private static let peekDuration: Duration = .seconds(6)
    private static let foldDelay: Duration = .milliseconds(350)

    private unowned let model: LetItBrewAppModel
    private let ear = NotchEarState()
    private let island = NotchIslandState()
    private var earPanel: NSPanel?
    private var islandPanel: NotchIslandPanel?
    private var geometry: SnoozyNotchEarGeometry?
    private var subscriptions: Set<AnyCancellable> = []
    private var eventMonitors: [Any] = []
    private var peekTrigger = NotchPeekTrigger()
    private var peekTask: Task<Void, Never>?
    private var foldTask: Task<Void, Never>?
    private var peekExpired = false
    private var pendingExpand = false
    private var pointerInside = false
    private var menuIsTracking = false

    init(model: LetItBrewAppModel) {
        self.model = model
        Publishers.CombineLatest4(
            model.$snoozyHome,
            model.$builtInDisplay,
            model.$uninstallState,
            model.$uninstallReportIsPresented
        )
        .map { _ in () }
        .merge(with: NotificationCenter.default
            .publisher(for: NSApplication.didChangeScreenParametersNotification)
            .map { _ in () })
        .receive(on: DispatchQueue.main)
        .sink { [weak self] in self?.updatePlacement() }
        .store(in: &subscriptions)

        model.$look.removeDuplicates()
            .sink { [weak self] look in
                self?.ear.look = look
                self?.island.look = look
            }
            .store(in: &subscriptions)
        model.$mood.removeDuplicates()
            .sink { [weak self] in self?.ear.mood = $0 }
            .store(in: &subscriptions)
        model.$menuBarToolTip.removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                guard let self else { return }
                self.ear.toolTip = self.model.menuBarToolTip
                self.ear.accessibilityLabel = self.model.menuBarAccessibilityLabel
            }
            .store(in: &subscriptions)
        model.$sessions.map { _ in () }
            .merge(with: model.$hasLoadedSessionSnapshot.map { _ in () })
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.observeWaits() }
            .store(in: &subscriptions)
        island.$contentHeight.removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.layoutIsland()
                self?.expandWhenMeasured()
            }
            .store(in: &subscriptions)
        NotificationCenter.default.publisher(for: NSMenu.didBeginTrackingNotification)
            .sink { [weak self] _ in self?.menuIsTracking = true }
            .store(in: &subscriptions)
        NotificationCenter.default.publisher(for: NSMenu.didEndTrackingNotification)
            .sink { [weak self] _ in self?.menuIsTracking = false }
            .store(in: &subscriptions)
    }

    private func updatePlacement() {
        guard model.snoozyIsShown,
              model.snoozyPlacement == .notch,
              let geometry = NSScreen.builtIn?.notchEarGeometry
        else {
            geometry = nil
            fold(animated: false)
            earPanel?.orderOut(nil)
            return
        }
        self.geometry = geometry
        if ear.islandRect != geometry.islandRect { ear.islandRect = geometry.islandRect }
        if ear.earRect != geometry.earRect { ear.earRect = geometry.earRect }
        if ear.shoulder != geometry.shoulder { ear.shoulder = geometry.shoulder }
        if ear.cornerRadius != geometry.cornerRadius { ear.cornerRadius = geometry.cornerRadius }
        if island.notchSize != geometry.notchRect.size { island.notchSize = geometry.notchRect.size }
        if island.notchShoulder != geometry.shoulder { island.notchShoulder = geometry.shoulder }
        if island.notchRadius != geometry.cornerRadius { island.notchRadius = geometry.cornerRadius }
        let panel = earPanel ?? makeEarPanel()
        if panel.frame != geometry.panelFrame { panel.setFrame(geometry.panelFrame, display: true) }
        if !panel.isVisible { panel.orderFrontRegardless() }
        layoutIsland()
    }

    private func makeEarPanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.contentView = NSHostingView(rootView: NotchEarView(state: ear) { [weak self] in
            self?.toggle()
        }
        .refreshesOnActivationAndPowerChanges(model))
        earPanel = panel
        return panel
    }

    private func makeIslandPanel() -> NotchIslandPanel {
        let panel = NotchIslandPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.acceptsMouseMovedEvents = true
        let actions = NotchIslandActions(
            close: { [weak self] in self?.fold(animated: true) },
            expand: { [weak self] in self?.open() },
            openSession: { [weak self] pid in
                self?.model.bringSessionForward(agentPID: pid)
                self?.fold(animated: true)
            }
        )
        let hostingView = NSHostingView(rootView: NotchIslandView(state: island, model: model, actions: actions))
        hostingView.sizingOptions = []
        panel.setHostedContent(hostingView)
        NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification, object: panel)
            .sink { [weak self] _ in self?.islandResignedKey() }
            .store(in: &subscriptions)
        islandPanel = panel
        return panel
    }

    private func toggle() {
        if island.mode == .open, island.expanded {
            fold(animated: true)
        } else {
            open()
        }
    }

    private func open() {
        guard geometry != nil else { return }
        peekTask?.cancel()
        foldTask?.cancel()
        peekExpired = false
        let panel = islandPanel ?? makeIslandPanel()
        let wasShown = island.mode != .hidden
        if wasShown {
            withAnimation(NotchIslandMetrics.motion) { island.mode = .open }
        } else {
            island.mode = .open
            island.expanded = false
        }
        layoutIsland()
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        installEventMonitors()
        requestExpand()
    }

    private func observeWaits() {
        let newlyWaiting = peekTrigger.observe(model.sessions, snapshotLoaded: model.hasLoadedSessionSnapshot)
        guard let peek = NotchPeekPresentation.next(
            newlyWaiting: newlyWaiting,
            livesInNotch: geometry != nil,
            panelIsOpen: island.mode == .open
        ) else { return }
        showPeek(peek)
    }

    private func showPeek(_ peek: NotchPeekPresentation) {
        foldTask?.cancel()
        peekExpired = false
        let panel = islandPanel ?? makeIslandPanel()
        if island.mode == .hidden {
            island.mode = .peek(peek)
            island.expanded = false
        } else {
            withAnimation(NotchIslandMetrics.motion) { island.mode = .peek(peek) }
        }
        layoutIsland()
        panel.orderFrontRegardless()
        installEventMonitors()
        requestExpand()
        peekTask?.cancel()
        peekTask = Task { [weak self] in
            try? await Task.sleep(for: Self.peekDuration)
            guard !Task.isCancelled else { return }
            self?.peekTimedOut()
        }
    }

    private func peekTimedOut() {
        guard case .peek = island.mode else { return }
        peekExpired = true
        if !pointerInside { fold(animated: true) }
    }

    private func requestExpand() {
        guard !island.expanded else { return }
        pendingExpand = true
        expandWhenMeasured()
    }

    private func expandWhenMeasured() {
        guard pendingExpand, island.mode != .hidden, let geometry,
              island.contentHeight > geometry.notchRect.height + 1
        else { return }
        pendingExpand = false
        DispatchQueue.main.async { [weak self] in
            guard let self, self.island.mode != .hidden, !self.island.expanded else { return }
            withAnimation(NotchIslandMetrics.motion) { self.island.expanded = true }
        }
    }

    private func fold(animated: Bool) {
        peekTask?.cancel()
        foldTask?.cancel()
        removeEventMonitors()
        pointerInside = false
        peekExpired = false
        guard island.mode != .hidden else { return }
        guard animated, let motion = NotchIslandMetrics.motion else {
            hideIsland()
            return
        }
        withAnimation(motion, completionCriteria: .removed) {
            island.expanded = false
        } completion: { [weak self] in
            guard let self, !self.island.expanded else { return }
            self.hideIsland()
        }
    }

    private func hideIsland() {
        pendingExpand = false
        island.expanded = false
        island.mode = .hidden
        island.contentHeight = 0
        islandPanel?.orderOut(nil)
    }

    private func layoutIsland() {
        guard let panel = islandPanel, let geometry else { return }
        let metrics = NotchIslandMetrics.of(island.mode)
        let frame = geometry.openFrame(size: CGSize(
            width: metrics.width,
            height: max(island.contentHeight, geometry.notchRect.height)
        ))
        if panel.frame != frame { panel.setFrame(frame, display: true) }
    }

    private func islandResignedKey() {
        guard island.mode == .open, !panelIsBusy else { return }
        fold(animated: true)
    }

    private var panelIsBusy: Bool {
        guard let panel = islandPanel else { return false }
        return panel.attachedSheet != nil
            || NSApp.modalWindow != nil
            || menuIsTracking
            || panel.firstResponder is NSTextView
            || panel.firstResponder is NSDatePicker
    }

    private func installEventMonitors() {
        guard eventMonitors.isEmpty else { return }
        let moved: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged]
        let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        if let monitor = NSEvent.addGlobalMonitorForEvents(matching: moved, handler: { [weak self] _ in
            MainActor.assumeIsolated { self?.pointerMoved() }
        }) { eventMonitors.append(monitor) }
        if let monitor = NSEvent.addLocalMonitorForEvents(matching: moved, handler: { [weak self] event in
            MainActor.assumeIsolated { self?.pointerMoved() }
            return event
        }) { eventMonitors.append(monitor) }
        if let monitor = NSEvent.addGlobalMonitorForEvents(matching: clicks, handler: { [weak self] _ in
            MainActor.assumeIsolated { self?.clickedOutside() }
        }) { eventMonitors.append(monitor) }
        if let monitor = NSEvent.addLocalMonitorForEvents(matching: clicks, handler: { [weak self] event in
            MainActor.assumeIsolated {
                if let self, event.window !== self.islandPanel, event.window?.sheetParent !== self.islandPanel {
                    self.clickedOutside()
                }
            }
            return event
        }) { eventMonitors.append(monitor) }
        if let monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown, handler: { [weak self] event in
            let folded = MainActor.assumeIsolated {
                guard let self, event.keyCode == SessionCardController.escapeKeyCode, self.island.mode == .open,
                      event.window === self.islandPanel
                else { return false }
                if self.island.sessionCard?.escape() == true { return true }
                self.fold(animated: true)
                return true
            }
            return folded ? nil : event
        }) { eventMonitors.append(monitor) }
        pointerMoved()
    }

    private func removeEventMonitors() {
        eventMonitors.forEach(NSEvent.removeMonitor)
        eventMonitors = []
    }

    private func pointerMoved() {
        guard let panel = islandPanel else { return }
        let inside = panel.frame.contains(NSEvent.mouseLocation)
        guard inside != pointerInside else { return }
        pointerInside = inside
        if inside {
            foldTask?.cancel()
            return
        }
        let foldsOnLeave: Bool = switch island.mode {
        case .open: true
        case .peek: peekExpired
        case .hidden: false
        }
        guard foldsOnLeave else { return }
        foldTask?.cancel()
        foldTask = Task { [weak self] in
            try? await Task.sleep(for: Self.foldDelay)
            guard !Task.isCancelled, let self, !self.pointerInside, !self.panelIsBusy,
                  self.island.sessionCard?.isInUseFromKeyboard != true
            else { return }
            self.fold(animated: true)
        }
    }

    private func clickedOutside() {
        guard let panel = islandPanel, island.mode == .open, !panelIsBusy,
              !panel.frame.contains(NSEvent.mouseLocation)
        else { return }
        fold(animated: true)
    }
}
