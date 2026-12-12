import AppKit

extension NSWindow {
    func setHostedContent(_ view: NSView) {
        let container = NSView(frame: contentLayoutRect)
        view.frame = container.bounds
        view.autoresizingMask = [.width, .height]
        container.addSubview(view)
        contentView = container
    }
}
