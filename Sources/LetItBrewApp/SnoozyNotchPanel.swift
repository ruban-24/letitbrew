import AppKit
import Combine
import LetItBrewAppCore
import SwiftUI

struct BuiltInDisplayReading: Equatable {
    var isOn: Bool
    var hasNotch: Bool
    var isOnAndMain: Bool
    var isFullScreen: Bool

    static let none = BuiltInDisplayReading(isOn: false, hasNotch: false, isOnAndMain: false, isFullScreen: false)

    @MainActor
    static func current() -> BuiltInDisplayReading {
        guard let screen = NSScreen.builtIn else { return .none }
        let isMain = screen.displayID == CGMainDisplayID()
        return BuiltInDisplayReading(
            isOn: true,
            hasNotch: screen.notchEarFrame != nil,
            isOnAndMain: isMain,
            isFullScreen: isMain && activeSpaceIsFullScreen(on: screen.displayID)
        )
    }

    // There is no public API for "this space is full screen". A full-screen
    // app shows an ordinary-level window from another process covering the
    // whole display, which is what this looks for.
    private static func activeSpaceIsFullScreen(on display: CGDirectDisplayID) -> Bool {
        let bounds = CGDisplayBounds(display)
        let ownPID = ProcessInfo.processInfo.processIdentifier
        guard let windows = CGWindowListCopyWindowInfo(
            [.optionOnScreenOnly, .excludeDesktopElements],
            kCGNullWindowID
        ) as? [[String: Any]] else { return false }
        return windows.contains { window in
            guard (window[kCGWindowLayer as String] as? Int) == 0,
                  (window[kCGWindowOwnerPID as String] as? pid_t) != ownPID,
                  let frame = window[kCGWindowBounds as String] as? NSDictionary,
                  let rect = CGRect(dictionaryRepresentation: frame)
            else { return false }
            return rect == bounds
        }
    }
}

private extension NSScreen {
    static var builtIn: NSScreen? {
        screens.first { CGDisplayIsBuiltin($0.displayID) != 0 }
    }

    var displayID: CGDirectDisplayID {
        deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID ?? 0
    }

    var notchEarFrame: NSRect? {
        let height = safeAreaInsets.top
        guard height > 0, let right = auxiliaryTopRightArea else { return nil }
        return NSRect(x: right.minX, y: frame.maxY - height, width: height + 8, height: height)
    }
}

@MainActor
final class SnoozyNotchPanel {
    private unowned let model: LetItBrewAppModel
    private var panel: NSPanel?
    private var popover: NSPopover?
    private var changes: AnyCancellable?

    init(model: LetItBrewAppModel) {
        self.model = model
        changes = model.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] in self?.update() }
        update()
    }

    private func update() {
        guard model.snoozyIsShown,
              model.snoozyPlacement == .notch,
              let frame = NSScreen.builtIn?.notchEarFrame
        else {
            popover?.close()
            panel?.orderOut(nil)
            return
        }
        let panel = panel ?? makePanel()
        if panel.frame != frame { panel.setFrame(frame, display: true) }
        if !panel.isVisible { panel.orderFrontRegardless() }
    }

    private func makePanel() -> NSPanel {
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
        panel.contentView = NSHostingView(rootView: SnoozyNotchEar { [weak self] in
            self?.toggleMenu()
        }.environmentObject(model))
        self.panel = panel
        return panel
    }

    private func toggleMenu() {
        if let popover, popover.isShown {
            popover.close()
            return
        }
        guard let anchor = panel?.contentView else { return }
        let popover = popover ?? makePopover()
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: anchor.bounds, of: anchor, preferredEdge: .minY)
    }

    private func makePopover() -> NSPopover {
        let popover = NSPopover()
        popover.behavior = .transient
        popover.contentViewController = NSHostingController(
            rootView: MenuBarContentView().environmentObject(model)
        )
        self.popover = popover
        return popover
    }
}

private struct SnoozyNotchEar: View {
    @EnvironmentObject private var model: LetItBrewAppModel
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            UnevenRoundedRectangle(bottomTrailingRadius: 8, style: .continuous)
                .fill(.black)
                .overlay {
                    MenuBarStatusIcon(
                        look: model.look,
                        mood: model.mood,
                        toolTip: model.menuBarToolTip,
                        onBlack: true
                    )
                }
        }
        .buttonStyle(.plain)
        .help(model.menuBarToolTip)
        .accessibilityLabel(model.menuBarAccessibilityLabel)
        .onReceive(NotificationCenter.default.publisher(
            for: NSApplication.didBecomeActiveNotification
        )) { _ in
            model.applicationDidBecomeActive()
        }
        .onReceive(NotificationCenter.default.publisher(
            for: Notification.Name.NSProcessInfoPowerStateDidChange
        )) { _ in
            model.refreshNow()
        }
    }
}
