import AppKit
import LetItBrewAppCore

@MainActor
enum SnoozyImages {
    enum Style: Hashable {
        case menuBar
        case onBlack
        case onLight
        case onDark
    }

    private struct Key: Hashable {
        let look: SnoozyLook
        let mood: SnoozyMood
        let blinking: Bool
        let side: CGFloat
        let style: Style
    }

    private static var cache: [Key: NSImage] = [:]

    static func image(
        look: SnoozyLook,
        mood: SnoozyMood,
        blinking: Bool = false,
        side: CGFloat,
        style: Style
    ) -> NSImage {
        let key = Key(look: look, mood: mood, blinking: blinking, side: side, style: style)
        if let image = cache[key] { return image }

        let isTemplate = style == .menuBar && mood != .needsYou
        let image = NSImage(size: NSSize(width: side, height: side), flipped: true) { rect in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            let ink: CGColor = switch style {
            case .menuBar: isTemplate ? NSColor.black.cgColor : NSColor.labelColor.cgColor
            case .onBlack: NSColor.white.cgColor
            case .onLight: resolved(SnoozyColors.inkNSColor, in: .aqua)
            case .onDark: resolved(SnoozyColors.inkNSColor, in: .darkAqua)
            }
            look.draw(
                in: context,
                mood: mood,
                blinking: blinking,
                scale: min(rect.width, rect.height) / SnoozyLook.canvas,
                style: SnoozyStyle(ink: ink, dot: SnoozyColors.orangeNSColor.cgColor)
            )
            return true
        }
        image.isTemplate = isTemplate
        if !isTemplate { image.cacheMode = .never }
        cache[key] = image
        return image
    }

    private static func resolved(_ color: NSColor, in appearance: NSAppearance.Name) -> CGColor {
        var resolved = color.cgColor
        NSAppearance(named: appearance)?.performAsCurrentDrawingAppearance {
            resolved = color.cgColor
        }
        return resolved
    }
}
