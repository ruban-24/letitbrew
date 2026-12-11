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
            hasNotch: screen.notchEarFrame != nil,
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

    static let earPadding: CGFloat = 8

    var notchEarFrame: NSRect? {
        let height = safeAreaInsets.top
        guard height > 0, let right = auxiliaryTopRightArea else { return nil }
        return NSRect(x: right.minX, y: frame.maxY - height, width: height + Self.earPadding, height: height)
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
        popover.show(relativeTo: anchor.bounds, of: anchor, preferredEdge: anchor.isFlipped ? .maxY : .minY)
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
                        style: .onBlack
                    )
                }
        }
        .buttonStyle(.plain)
        .help(model.menuBarToolTip)
        .accessibilityLabel(model.menuBarAccessibilityLabel)
        .refreshesOnActivationAndPowerChanges(model)
    }
}
