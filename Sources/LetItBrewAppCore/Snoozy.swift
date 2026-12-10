import CoreGraphics
import Foundation

/// What Snoozy is doing, shown by its face in the menu bar.
public enum SnoozyMood: Equatable, Sendable, CaseIterable {
    case asleep
    case awake
    case needsYou
    case paused

    public static func resolve(
        isPaused: Bool,
        isKeepingAwake: Bool,
        isWaitingForYou: Bool
    ) -> SnoozyMood {
        if isPaused { return .paused }
        if isWaitingForYou { return .needsYou }
        if isKeepingAwake { return .awake }
        return .asleep
    }
}

/// How a look is painted: a single-colour template for the menu bar, or the
/// full-colour robot for Settings and the Welcome flow.
public enum SnoozyStyle: Sendable {
    case template(ink: CGColor, dot: CGColor)
    case colour(dot: CGColor)
}

/// One of Snoozy's four designs, drawn on a 24-unit grid with y pointing down.
public enum SnoozyLook: String, Equatable, Sendable, CaseIterable {
    case nightcap
    case tvHead
    case catBot
    case bearBot

    public static let `default`: SnoozyLook = .nightcap
    public static let canvas: CGFloat = 24

    public init(storedValue: String?) {
        self = storedValue.flatMap(Self.init(rawValue:)) ?? .default
    }

    public var displayName: String {
        switch self {
        case .nightcap: "Nightcap"
        case .tvHead: "TV-head"
        case .catBot: "Cat-bot"
        case .bearBot: "Bear-bot"
        }
    }

    // MARK: Animation

    /// The awake loop: 24 frames of 200 ms, two slow bobs and one blink.
    public static let frameInterval: Duration = .milliseconds(200)
    static let awakeFrameCount = 24
    private static let bobPeriod = 12
    private static let bobHeight: CGFloat = 0.7
    private static let blinkFrame = 22
    private static let blinkScale: CGFloat = 0.12

    public func frameCount(for mood: SnoozyMood, reduceMotion: Bool, lowPowerMode: Bool) -> Int {
        guard mood == .awake, !reduceMotion, !lowPowerMode else { return 1 }
        return Self.awakeFrameCount
    }

    public static func frame(after frame: Int, count: Int) -> Int {
        count > 1 ? (frame + 1) % count : 0
    }

    static func bobOffset(frame: Int) -> CGFloat {
        let phase = CGFloat(frame % bobPeriod) / CGFloat(bobPeriod)
        return -bobHeight * (1 - cos(2 * .pi * phase)) / 2
    }

    static func eyeScale(frame: Int) -> CGFloat {
        frame % awakeFrameCount == blinkFrame ? blinkScale : 1
    }

    // MARK: Drawing

    public func draw(
        in context: CGContext,
        mood: SnoozyMood,
        frame: Int,
        scale: CGFloat,
        style: SnoozyStyle
    ) {
        let step = ((frame % Self.awakeFrameCount) + Self.awakeFrameCount) % Self.awakeFrameCount
        let palette = SnoozyPalette(look: self, style: style)

        context.saveGState()
        defer { context.restoreGState() }
        context.scaleBy(x: scale, y: scale)
        context.setLineCap(.round)
        context.setLineJoin(.round)

        context.saveGState()
        if mood == .awake { context.translateBy(x: 0, y: Self.bobOffset(frame: step)) }
        drawFigure(in: context, mood: mood, frame: step, palette: palette)
        context.restoreGState()

        switch mood {
        case .paused:
            let slash = SnoozyShapes.slash
            context.saveGState()
            context.setBlendMode(.clear)
            context.setLineWidth(4.4)
            context.addPath(slash)
            context.strokePath()
            context.restoreGState()
            context.setStrokeColor(palette.line)
            context.setLineWidth(1.7)
            context.addPath(slash)
            context.strokePath()
        case .needsYou:
            context.saveGState()
            context.setBlendMode(.clear)
            context.fillEllipse(in: SnoozyShapes.circle(20, 4.4, 4.2))
            context.restoreGState()
            context.setFillColor(palette.dot)
            context.fillEllipse(in: SnoozyShapes.circle(20, 4.4, 2.9))
        case .asleep, .awake:
            break
        }
    }

    private func drawFigure(in context: CGContext, mood: SnoozyMood, frame: Int, palette: SnoozyPalette) {
        drawBack(in: context, palette: palette)

        if palette.isTemplate {
            context.setFillColor(palette.ink)
            let head = CGMutablePath()
            head.addPath(SnoozyShapes.head)
            head.addPath(SnoozyShapes.screen)
            context.addPath(head)
            context.fillPath(using: .evenOdd)
            context.addPath(SnoozyShapes.body)
            context.fillPath()
        } else {
            fillAndStroke(SnoozyShapes.body, fill: palette.shell, in: context, palette: palette, width: 0.8)
            fillAndStroke(SnoozyShapes.head, fill: palette.shell, in: context, palette: palette, width: 0.8)
            context.setFillColor(mood == .paused ? palette.screenOff : palette.screen)
            context.addPath(SnoozyShapes.screen)
            context.fillPath()
        }

        drawFront(in: context, palette: palette)
        drawEyes(in: context, mood: mood, frame: frame, colour: palette.eye)
    }

    private func drawBack(in context: CGContext, palette: SnoozyPalette) {
        switch self {
        case .nightcap:
            break
        case .tvHead:
            for x in [2.6, 19.5] as [CGFloat] {
                let ear = CGPath(
                    roundedRect: CGRect(x: x, y: 10.4, width: 1.9, height: 4.2),
                    cornerWidth: 0.95, cornerHeight: 0.95, transform: nil
                )
                fillAndStroke(ear, fill: palette.accent, in: context, palette: palette, width: 0.8)
            }
            let antenna = CGMutablePath()
            antenna.move(to: CGPoint(x: 12, y: 7))
            antenna.addLine(to: CGPoint(x: 12, y: 4.2))
            context.setStrokeColor(palette.isTemplate ? palette.ink : palette.line)
            context.setLineWidth(1.3)
            context.addPath(antenna)
            context.strokePath()
            fillAndStroke(
                CGPath(ellipseIn: SnoozyShapes.circle(12, 3.1, 1.5), transform: nil),
                fill: palette.accent, in: context, palette: palette, width: 0.8
            )
        case .catBot:
            for ear in SnoozyShapes.catEars {
                fillAndStroke(ear, fill: palette.shell, in: context, palette: palette, width: 0.8)
            }
            guard !palette.isTemplate else { return }
            context.setFillColor(palette.line)
            for inner in SnoozyShapes.catInnerEars {
                context.addPath(inner)
                context.fillPath()
            }
            context.setStrokeColor(palette.line)
            context.setLineWidth(1)
            context.addPath(SnoozyShapes.catTail)
            context.strokePath()
        case .bearBot:
            for x in [6.3, 17.7] as [CGFloat] {
                fillAndStroke(
                    CGPath(ellipseIn: SnoozyShapes.circle(x, 7.3, 2.6), transform: nil),
                    fill: palette.accent, in: context, palette: palette, width: 0.8
                )
            }
        }
    }

    private func drawFront(in context: CGContext, palette: SnoozyPalette) {
        switch self {
        case .nightcap:
            let pompom = CGPath(ellipseIn: SnoozyShapes.circle(21, 8.9, 1.7), transform: nil)
            if palette.isTemplate {
                context.setFillColor(palette.ink)
                context.addPath(SnoozyShapes.cap)
                context.fillPath()
                context.addPath(pompom)
                context.fillPath()
                return
            }
            fillAndStroke(SnoozyShapes.cap, fill: palette.accent, in: context, palette: palette, width: 0.8)
            context.saveGState()
            context.addPath(SnoozyShapes.cap)
            context.clip()
            context.setFillColor(palette.accent2)
            for stripe in SnoozyShapes.capStripes {
                context.addPath(stripe)
                context.fillPath()
            }
            context.restoreGState()
            fillAndStroke(SnoozyShapes.capBrim, fill: palette.accent2, in: context, palette: palette, width: 0.7)
            fillAndStroke(pompom, fill: palette.accent2, in: context, palette: palette, width: 0.8)
        case .bearBot:
            guard !palette.isTemplate else { return }
            context.setFillColor(palette.eye)
            context.addPath(SnoozyShapes.heart)
            context.fillPath()
        case .tvHead, .catBot:
            break
        }
    }

    private func drawEyes(in context: CGContext, mood: SnoozyMood, frame: Int, colour: CGColor) {
        context.setFillColor(colour)
        context.setStrokeColor(colour)
        switch mood {
        case .paused:
            return
        case .asleep:
            context.setLineWidth(1)
            for x in [8.5, 13.3] as [CGFloat] {
                let lid = CGMutablePath()
                lid.move(to: CGPoint(x: x, y: 12.1))
                lid.addQuadCurve(to: CGPoint(x: x + 2.2, y: 12.1), control: CGPoint(x: x + 1.1, y: 13.4))
                context.addPath(lid)
            }
            context.strokePath()
        case .needsYou:
            context.fillEllipse(in: SnoozyShapes.circle(9.6, 12.4, 1.35))
            context.fillEllipse(in: SnoozyShapes.circle(14.4, 12.4, 1.35))
        case .awake:
            context.saveGState()
            let centreY: CGFloat = 12.975
            context.translateBy(x: 0, y: centreY)
            context.scaleBy(x: 1, y: Self.eyeScale(frame: frame))
            context.translateBy(x: 0, y: -centreY)
            for x in [8.8, 13.6] as [CGFloat] {
                context.addPath(CGPath(
                    roundedRect: CGRect(x: x, y: 11.2, width: 1.6, height: 2.5),
                    cornerWidth: 0.8, cornerHeight: 0.8, transform: nil
                ))
            }
            context.fillPath()
            let mouth = CGMutablePath()
            mouth.move(to: CGPoint(x: 11.1, y: 14.4))
            mouth.addQuadCurve(to: CGPoint(x: 12.9, y: 14.4), control: CGPoint(x: 12, y: 15.1))
            context.setLineWidth(0.8)
            context.addPath(mouth)
            context.strokePath()
            context.restoreGState()
        }
    }

    /// Template parts are solid ink with no outline; colour parts get a fill
    /// and the look's line colour around them.
    private func fillAndStroke(
        _ path: CGPath,
        fill: CGColor,
        in context: CGContext,
        palette: SnoozyPalette,
        width: CGFloat
    ) {
        context.setFillColor(palette.isTemplate ? palette.ink : fill)
        context.addPath(path)
        guard !palette.isTemplate else {
            context.fillPath()
            return
        }
        context.setStrokeColor(palette.line)
        context.setLineWidth(width)
        context.drawPath(using: .fillStroke)
    }
}

/// The colours of one look in one style. In template style every part is ink.
private struct SnoozyPalette {
    let isTemplate: Bool
    let ink: CGColor
    let dot: CGColor
    let shell: CGColor
    let accent: CGColor
    let accent2: CGColor
    let line: CGColor
    let screen: CGColor
    let screenOff: CGColor
    let eye: CGColor

    init(look: SnoozyLook, style: SnoozyStyle) {
        switch style {
        case let .template(ink, dot):
            isTemplate = true
            self.ink = ink
            self.dot = dot
            shell = ink
            accent = ink
            accent2 = ink
            line = ink
            screen = ink
            screenOff = ink
            eye = ink
        case let .colour(dot):
            isTemplate = false
            self.dot = dot
            screenOff = Self.rgb(0x0C0D14)
            let hex: (shell: Int, accent: Int, accent2: Int, line: Int, eye: Int) = switch look {
            case .nightcap: (0xFFFFFF, 0x2F3B7A, 0xF6D36B, 0x1B2350, 0xF6D36B)
            case .tvHead: (0xEFE7FB, 0xB79BE6, 0xB79BE6, 0x3B2A5C, 0xFFFFFF)
            case .catBot: (0xF6B48F, 0xE8946B, 0xE8946B, 0x2B2B30, 0xFFF5E8)
            case .bearBot: (0xDCD7E0, 0xB9A6E6, 0xB9A6E6, 0x3A3540, 0xC9B6FF)
            }
            shell = Self.rgb(hex.shell)
            accent = Self.rgb(hex.accent)
            accent2 = Self.rgb(hex.accent2)
            line = Self.rgb(hex.line)
            screen = line
            ink = line
            eye = Self.rgb(hex.eye)
        }
    }

    private static func rgb(_ hex: Int) -> CGColor {
        CGColor(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}

/// Shapes from the approved mockups (docs/design/snoozy-2.0/mockups), in grid units.
private enum SnoozyShapes {
    static func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> CGRect {
        CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)
    }

    static var head: CGPath {
        CGPath(
        roundedRect: CGRect(x: 4, y: 7, width: 16, height: 11),
        cornerWidth: 3.5, cornerHeight: 3.5, transform: nil
    )
    }

    static var screen: CGPath {
        CGPath(
        roundedRect: CGRect(x: 6, y: 9, width: 12, height: 7),
        cornerWidth: 2, cornerHeight: 2, transform: nil
    )
    }

    static var body: CGPath {
        CGPath(
        roundedRect: CGRect(x: 8, y: 17.4, width: 8, height: 4.6),
        cornerWidth: 1.6, cornerHeight: 1.6, transform: nil
    )
    }

    static var slash: CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 3, y: 2.6))
        path.addLine(to: CGPoint(x: 21, y: 21.6))
        return path
    }

    static var cap: CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 3.9, y: 8.6))
        path.addCurve(to: CGPoint(x: 12.4, y: 2.2), control1: CGPoint(x: 4.2, y: 4.2), control2: CGPoint(x: 8, y: 2))
        path.addCurve(to: CGPoint(x: 20.8, y: 7.5), control1: CGPoint(x: 16.3, y: 2.4), control2: CGPoint(x: 19.3, y: 4.3))
        path.addLine(to: CGPoint(x: 18.9, y: 8.6))
        path.closeSubpath()
        return path
    }

    static var capStripes: [CGPath] {
        [CGFloat(6), 12.6, 19.2].map { x in
            polygon([(x, 1), (x + 3.4, 1), (x - 0.4, 10), (x - 3.8, 10)])
        }
    }

    static var capBrim: CGPath {
        CGPath(
        roundedRect: CGRect(x: 3.6, y: 7.1, width: 16.4, height: 2),
        cornerWidth: 1, cornerHeight: 1, transform: nil
    )
    }

    static var catEars: [CGPath] { [
        polygon([(4.6, 8.6), (6, 2.8), (10.2, 7.2)]),
        polygon([(19.4, 8.6), (18, 2.8), (13.8, 7.2)]),
    ] }

    static var catInnerEars: [CGPath] { [
        polygon([(6.2, 5), (6.7, 3.9), (8.3, 5.6)]),
        polygon([(17.8, 5), (17.3, 3.9), (15.7, 5.6)]),
    ] }

    static var catTail: CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 16.4, y: 20.6))
        path.addCurve(to: CGPoint(x: 19.8, y: 18), control1: CGPoint(x: 19, y: 20.6), control2: CGPoint(x: 20, y: 19.4))
        path.addCurve(to: CGPoint(x: 18.4, y: 18), control1: CGPoint(x: 19.6, y: 17), control2: CGPoint(x: 18.4, y: 17))
        return path
    }

    static var heart: CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 12, y: 21.4))
        path.addCurve(to: CGPoint(x: 10.5, y: 19.7), control1: CGPoint(x: 11.1, y: 20.8), control2: CGPoint(x: 10.5, y: 20.3))
        path.addQuadCurve(to: CGPoint(x: 12, y: 19.3), control: CGPoint(x: 10.9, y: 18.4))
        path.addQuadCurve(to: CGPoint(x: 13.5, y: 19.7), control: CGPoint(x: 13.1, y: 18.4))
        path.addCurve(to: CGPoint(x: 12, y: 21.4), control1: CGPoint(x: 13.5, y: 20.3), control2: CGPoint(x: 12.9, y: 20.8))
        path.closeSubpath()
        return path
    }

    private static func polygon(_ points: [(CGFloat, CGFloat)]) -> CGPath {
        let path = CGMutablePath()
        path.addLines(between: points.map { CGPoint(x: $0.0, y: $0.1) })
        path.closeSubpath()
        return path
    }
}

/// The preference that remembers the chosen look. A missing or unknown value,
/// such as a Let It Brew icon name, is Nightcap.
public struct SnoozyLookPreference {
    public static let key = "snoozyLook"
    private let defaults: UserDefaults

    public init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    public func load() -> SnoozyLook {
        SnoozyLook(storedValue: defaults.string(forKey: Self.key))
    }

    public func save(_ look: SnoozyLook) {
        defaults.set(look.rawValue, forKey: Self.key)
    }
}

public enum MenuBarToolTipCopy {
    public static func resolve(
        mood: SnoozyMood,
        workingCount: Int,
        waitingCount: Int,
        isKeepingAwake: Bool,
        idleReason: String
    ) -> String {
        switch mood {
        case .paused:
            return "Let It Brew is paused"
        case .needsYou:
            let needs = waitingCount == 1
                ? "1 agent needs you"
                : "\(waitingCount) agents need you"
            return isKeepingAwake ? "Keeping awake · \(needs)" : needs
        case .awake:
            switch workingCount {
            case 0: return "Keeping awake"
            case 1: return "Keeping awake · 1 agent working"
            default: return "Keeping awake · \(workingCount) agents working"
            }
        case .asleep:
            return idleReason
        }
    }
}
