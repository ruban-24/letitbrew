import AppKit
import LetItBrewAppCore
import SwiftUI

struct MenuBarStatusIcon: View {
    let look: SnoozyLook
    let mood: SnoozyMood
    let toolTip: String
    var style = SnoozyImages.Style.menuBar
    private static let size: CGFloat = 18

    var body: some View {
        SnoozyFace(look: look, mood: mood, size: Self.size, style: style, blinks: true)
            .onAppear { MenuBarStatusItemToolTip.apply(toolTip) }
            .onChange(of: toolTip) { _, newValue in MenuBarStatusItemToolTip.apply(newValue) }
    }
}

@MainActor
private enum MenuBarStatusItemToolTip {
    static func apply(_ text: String) {
        DispatchQueue.main.async {
            for window in NSApp.windows where window.className == "NSStatusBarWindow" {
                guard let button = statusBarButton(in: window.contentView) else { continue }
                button.toolTip = text
            }
        }
    }

    private static func statusBarButton(in view: NSView?) -> NSStatusBarButton? {
        guard let view else { return nil }
        if let button = view as? NSStatusBarButton { return button }
        for subview in view.subviews {
            if let button = statusBarButton(in: subview) { return button }
        }
        return nil
    }
}
