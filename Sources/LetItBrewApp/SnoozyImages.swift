import AppKit
import LetItBrewAppCore

@MainActor
enum SnoozyImages {
    enum Style: Hashable {
        case menuBar
        case onBlack
        case colour
    }

    private struct Key: Hashable {
        let look: SnoozyLook
        let mood: SnoozyMood
        let frame: Int
        let side: CGFloat
        let style: Style
    }

    private static var cache: [Key: NSImage] = [:]

    static func image(
        look: SnoozyLook,
        mood: SnoozyMood,
        frame: Int,
        side: CGFloat,
        style: Style
    ) -> NSImage {
        let key = Key(look: look, mood: mood, frame: frame, side: side, style: style)
        if let image = cache[key] { return image }

        let isTemplate = style == .menuBar && mood != .needsYou
        let image = NSImage(size: NSSize(width: side, height: side), flipped: true) { rect in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            let dot = NSColor.systemOrange.cgColor
            let drawing: SnoozyStyle = switch style {
            case .colour: .colour(dot: dot)
            case .onBlack: .template(ink: NSColor.white.cgColor, dot: dot)
            case .menuBar: .template(
                ink: isTemplate ? NSColor.black.cgColor : NSColor.labelColor.cgColor,
                dot: dot
            )
            }
            look.draw(
                in: context,
                mood: mood,
                frame: frame,
                scale: min(rect.width, rect.height) / SnoozyLook.canvas,
                style: drawing
            )
            return true
        }
        image.isTemplate = isTemplate
        if !isTemplate { image.cacheMode = .never }
        cache[key] = image
        return image
    }
}
