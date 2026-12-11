import AppKit
import LetItBrewAppCore
import SwiftUI

struct MenuBarStatusIcon: View {
    let look: SnoozyLook
    let mood: SnoozyMood
    let toolTip: String
    var style = SnoozyImages.Style.menuBar
    private static let size: CGFloat = 18

    @State private var frame = 0
    @State private var reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    @State private var lowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled

    private var frameCount: Int {
        look.frameCount(for: mood, reduceMotion: reduceMotion, lowPowerMode: lowPowerMode)
    }

    var body: some View {
        Image(nsImage: SnoozyImages.image(
            look: look,
            mood: mood,
            frame: frameCount > 1 ? frame % frameCount : 0,
            side: Self.size,
            style: style
        ))
        .task(id: frameCount) {
            frame = 0
            guard frameCount > 1 else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: SnoozyLook.frameInterval)
                frame = SnoozyLook.frame(after: frame, count: frameCount)
            }
        }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(
            for: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification
        )) { _ in
            reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        }
        .onReceive(NotificationCenter.default.publisher(
            for: Notification.Name.NSProcessInfoPowerStateDidChange
        ).receive(on: RunLoop.main)) { _ in
            lowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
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
