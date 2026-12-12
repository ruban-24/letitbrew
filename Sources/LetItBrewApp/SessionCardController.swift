import AppKit
import Combine
import LetItBrewAppCore
import SwiftUI

@MainActor
final class SessionCardController: ObservableObject {
    static let escapeKeyCode: UInt16 = 53

    @Published private(set) var selectedID: String?
    let focusRequests = PassthroughSubject<MenuFocus, Never>()
    var handlesEscape = true

    private var state = SessionCardState()
    private var timerTask: Task<Void, Never>?
    private var eventMonitor: Any?

    var isInUseFromKeyboard: Bool { state.isInUseFromKeyboard }

    func update(_ change: (inout SessionCardState) -> Void) {
        let timer = state.timer
        change(&state)
        if state.timer != timer { restartTimer() }
        guard selectedID != state.selectedID else { return }
        selectedID = state.selectedID
        if selectedID == nil {
            removeEventMonitor()
        } else {
            installEventMonitor()
        }
    }

    func escape() -> Bool {
        var source: String?
        update { source = $0.escape() }
        guard let source else { return false }
        focusRequests.send(.open(source))
        return true
    }

    private func restartTimer() {
        timerTask?.cancel()
        timerTask = state.timer.map { timer in
            Task { [weak self] in
                try? await Task.sleep(for: .seconds(timer.delay))
                guard !Task.isCancelled else { return }
                self?.update { $0.timerFired() }
            }
        }
    }

    private func installEventMonitor() {
        guard eventMonitor == nil else { return }
        let events: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel, .keyDown]
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: events) { [weak self] event in
            let isHandled = MainActor.assumeIsolated { self?.handle(event) ?? false }
            return isHandled ? nil : event
        }
    }

    private func removeEventMonitor() {
        if let eventMonitor { NSEvent.removeMonitor(eventMonitor) }
        eventMonitor = nil
    }

    private func handle(_ event: NSEvent) -> Bool {
        switch event.type {
        case .keyDown:
            return handlesEscape && event.keyCode == Self.escapeKeyCode && escape()
        case .scrollWheel:
            if event.scrollingDeltaX != 0 || event.scrollingDeltaY != 0 { update { $0.dismiss() } }
        default:
            update { $0.pointerPressed() }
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
