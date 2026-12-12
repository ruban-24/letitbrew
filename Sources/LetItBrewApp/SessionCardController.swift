import AppKit
import Combine
import LetItBrewAppCore
import SwiftUI

enum MenuFocus: Hashable {
    case enabledSwitch
    case open(String)
    case stopTracking(String)

    var sessionID: String? {
        switch self {
        case .enabledSwitch: nil
        case .open(let id), .stopTracking(let id): id
        }
    }
}

@MainActor
final class SessionCardController: ObservableObject {
    static let escapeKeyCode: UInt16 = 53

    @Published private(set) var selectedID: String?
    let focusRequests = PassthroughSubject<MenuFocus, Never>()
    var cardFrame: CGRect?
    var handlesEscape = true

    private var isHeldByKeyboard = false
    private var pointerIsOnCard = false
    private var hoveredID: String?
    private var pendingID: String?
    private var suppressedHoverID: String?
    private var suppressedFocus: MenuFocus?
    private var lastSourcePoint: CGPoint?
    private var pendingTask: Task<Void, Never>?
    private var eventMonitor: Any?

    var isInUseFromKeyboard: Bool { selectedID != nil && isHeldByKeyboard }

    func pointerMoved(over id: String, at point: CGPoint) {
        hoveredID = id
        if id == selectedID {
            lastSourcePoint = point
            cancelPending()
            return
        }
        guard !isHeldByKeyboard, id != suppressedHoverID, id != pendingID else { return }
        let delay = SessionHoverPolicy.delay(from: lastSourcePoint, to: point, card: cardFrame)
        schedule(after: delay) { [weak self] in
            self?.lastSourcePoint = point
            self?.select(id)
        }
        pendingID = id
    }

    func pointerLeft(_ id: String) {
        if hoveredID == id { hoveredID = nil }
        if suppressedHoverID == id { suppressedHoverID = nil }
        pointerLeftTarget()
    }

    func pointerOnCard(_ isOnCard: Bool) {
        pointerIsOnCard = isOnCard
        if isOnCard {
            cancelPending()
        } else {
            pointerLeftTarget()
        }
    }

    func focusChanged(to focus: MenuFocus?, showsCard: Bool) {
        guard focus == nil || focus != suppressedFocus else { return }
        suppressedFocus = nil
        if showsCard, let id = focus?.sessionID {
            show(id, fromKeyboard: true)
        } else if isHeldByKeyboard {
            dismiss()
        }
    }

    func showDetails(_ id: String) {
        show(id, fromKeyboard: isHeldByKeyboard || hoveredID != id)
    }

    func show(_ id: String, fromKeyboard: Bool) {
        cancelPending()
        suppressedHoverID = nil
        isHeldByKeyboard = fromKeyboard
        select(id)
    }

    func escape() -> Bool {
        guard let id = selectedID else { return false }
        suppressedHoverID = hoveredID
        suppressedFocus = .open(id)
        dismiss()
        focusRequests.send(.open(id))
        return true
    }

    func dismiss() {
        cancelPending()
        if let eventMonitor { NSEvent.removeMonitor(eventMonitor) }
        eventMonitor = nil
        isHeldByKeyboard = false
        pointerIsOnCard = false
        lastSourcePoint = nil
        cardFrame = nil
        if selectedID != nil { selectedID = nil }
    }

    private func select(_ id: String) {
        pendingID = nil
        if selectedID != id { selectedID = id }
        installEventMonitor()
    }

    private func pointerLeftTarget() {
        guard !isHeldByKeyboard else { return }
        cancelPending()
        guard selectedID != nil else { return }
        schedule(after: SessionHoverPolicy.exitDelay) { [weak self] in self?.dismiss() }
    }

    private func schedule(after delay: TimeInterval, _ action: @escaping @MainActor () -> Void) {
        cancelPending()
        pendingTask = Task {
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled else { return }
            action()
        }
    }

    private func cancelPending() {
        pendingTask?.cancel()
        pendingTask = nil
        pendingID = nil
    }

    private func installEventMonitor() {
        guard eventMonitor == nil else { return }
        let events: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel, .keyDown]
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: events) { [weak self] event in
            let isHandled = MainActor.assumeIsolated { self?.handle(event) ?? false }
            return isHandled ? nil : event
        }
    }

    private func handle(_ event: NSEvent) -> Bool {
        switch event.type {
        case .keyDown:
            return handlesEscape && event.keyCode == Self.escapeKeyCode && escape()
        case .scrollWheel:
            if event.scrollingDeltaX != 0 || event.scrollingDeltaY != 0 { dismiss() }
        default:
            if !pointerIsOnCard, hoveredID != selectedID { dismiss() }
        }
        return false
    }
}

private struct SessionCardHostKey: EnvironmentKey {
    static let defaultValue: (@MainActor (SessionCardController?) -> Void)? = nil
}

extension EnvironmentValues {
    var sessionCardHost: (@MainActor (SessionCardController?) -> Void)? {
        get { self[SessionCardHostKey.self] }
        set { self[SessionCardHostKey.self] = newValue }
    }
}

struct SurfaceVisibilityReader: NSViewRepresentable {
    let onChange: @MainActor (Bool) -> Void

    func makeNSView(context: Context) -> ReaderView { ReaderView() }

    func updateNSView(_ view: ReaderView, context: Context) { view.onChange = onChange }

    final class ReaderView: NSView {
        var onChange: (@MainActor (Bool) -> Void)?
        private var subscription: AnyCancellable?
        private var isShown = false

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            isShown = window?.occlusionState.contains(.visible) ?? false
            subscription = window.map { window in
                NotificationCenter.default
                    .publisher(for: NSWindow.didChangeOcclusionStateNotification, object: window)
                    .sink { [weak self, weak window] _ in
                        MainActor.assumeIsolated {
                            self?.update(isShown: window?.occlusionState.contains(.visible) ?? false)
                        }
                    }
            }
        }

        private func update(isShown: Bool) {
            guard isShown != self.isShown else { return }
            self.isShown = isShown
            onChange?(isShown)
        }
    }
}
