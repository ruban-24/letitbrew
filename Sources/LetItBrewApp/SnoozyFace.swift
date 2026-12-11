import AppKit
import LetItBrewAppCore
import SwiftUI

struct SnoozyFace: View {
    let look: SnoozyLook
    let mood: SnoozyMood
    let size: CGFloat
    var style: SnoozyImages.Style?
    var blinks = false

    @Environment(\.colorScheme) private var colorScheme
    @State private var blinking = false
    @State private var reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    @State private var lowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled

    private var blinkIsAllowed: Bool {
        blinks && SnoozyBlink.isAllowed(mood: mood, reduceMotion: reduceMotion, lowPowerMode: lowPowerMode)
    }

    var body: some View {
        Image(nsImage: SnoozyImages.image(
            look: look,
            mood: mood,
            blinking: blinking && blinkIsAllowed,
            side: size,
            style: style ?? (colorScheme == .dark ? .onDark : .onLight)
        ))
        .frame(width: size, height: size)
        .task(id: blinkIsAllowed) {
            blinking = false
            guard blinkIsAllowed else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: SnoozyBlink.wait(fraction: .random(in: 0...1)))
                guard !Task.isCancelled else { return }
                blinking = true
                try? await Task.sleep(for: SnoozyBlink.duration)
                blinking = false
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
    }
}
