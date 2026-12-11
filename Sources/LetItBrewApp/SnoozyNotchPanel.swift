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
            auxiliaryTopRightMinX: auxiliaryTopRightArea?.minX
        )
    }
}

@MainActor
private final class NotchEarLayout: ObservableObject {
    @Published var earRect: CGRect = .zero
}

@MainActor
final class SnoozyNotchPanel {
    private unowned let model: LetItBrewAppModel
    private var panel: NSPanel?
    private var popover: NSPopover?
    private var changes: AnyCancellable?
    private let layout = NotchEarLayout()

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
              let geometry = NSScreen.builtIn?.notchEarGeometry
        else {
            popover?.close()
            panel?.orderOut(nil)
            return
        }
        let panel = panel ?? makePanel()
        if layout.earRect != geometry.earRect { layout.earRect = geometry.earRect }
        if panel.frame != geometry.panelFrame { panel.setFrame(geometry.panelFrame, display: true) }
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
        panel.contentView = NSHostingView(rootView: SnoozyNotchEar(layout: layout) { [weak self] in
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
        popover.show(relativeTo: layout.earRect, of: anchor, preferredEdge: anchor.isFlipped ? .maxY : .minY)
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
    @ObservedObject var layout: NotchEarLayout
    let open: () -> Void

    var body: some View {
        ZStack(alignment: .leading) {
            UnevenRoundedRectangle(bottomTrailingRadius: 8, style: .continuous)
                .fill(.black)
            Button(action: open) {
                Color.clear
                    .contentShape(Rectangle())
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
            .frame(width: layout.earRect.width, height: layout.earRect.height)
            .padding(.leading, layout.earRect.minX)
            .help(model.menuBarToolTip)
            .accessibilityLabel(model.menuBarAccessibilityLabel)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .refreshesOnActivationAndPowerChanges(model)
    }
}
