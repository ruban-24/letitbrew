import AppKit
import SwiftUI

@MainActor
private final class ProbeHost: NSHostingView<AnyView> {
    private var isUpdatingConstraints = false
    private(set) var reentrantPasses = 0

    override func updateConstraints() {
        isUpdatingConstraints = true
        super.updateConstraints()
        isUpdatingConstraints = false
    }

    override var needsUpdateConstraints: Bool {
        get { super.needsUpdateConstraints }
        set {
            if newValue, isUpdatingConstraints { reentrantPasses += 1 }
            super.needsUpdateConstraints = newValue
        }
    }
}

@main
private enum NotchPanelHostingTests {
    private static let screenTop: CGFloat = 982
    private static let heights: [CGFloat] = [32, 681, 681, 697, 681, 346, 697, 32]

    @MainActor
    static func main() {
        NSApplication.shared.setActivationPolicy(.accessory)
        let panel = NSPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        let host = ProbeHost(rootView: AnyView(
            VStack(spacing: 0) {
                Color.black.frame(height: 32).onHover { _ in }
                ScrollView { Color.gray.frame(height: 750) }.frame(height: 600)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        ))
        host.sizingOptions = []
        panel.setHostedContent(host)

        var failures: [String] = []
        for height in heights {
            let before = host.reentrantPasses
            panel.setFrame(CGRect(x: 476, y: screenTop - height, width: 560, height: height), display: true)
            panel.updateConstraintsIfNeeded()
            panel.layoutIfNeeded()
            host.layoutSubtreeIfNeeded()
            CATransaction.flush()
            if host.reentrantPasses != before {
                failures.append("resize to \(height) pt asked for another constraint pass from inside the pass")
            }
            if host.window !== panel || host.frame.size != panel.contentLayoutRect.size {
                failures.append("resize to \(height) pt left the island at \(host.frame.size), panel content \(panel.contentLayoutRect.size)")
            }
        }
        guard failures.isEmpty else {
            print("FAIL:\n" + failures.joined(separator: "\n"))
            exit(1)
        }
        print("PASS: the notch island follows every top-anchored resize without re-entering the constraint pass")
        exit(0)
    }
}
