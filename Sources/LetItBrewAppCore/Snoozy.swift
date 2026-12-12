import CoreGraphics
import Foundation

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

public enum SnoozyBlink {
    public static let duration: Duration = .milliseconds(150)

    public static func wait(fraction: Double) -> Duration {
        .milliseconds(Int((4_000 + 2_000 * min(max(fraction, 0), 1)).rounded()))
    }

    public static func isAllowed(mood: SnoozyMood, reduceMotion: Bool, lowPowerMode: Bool) -> Bool {
        mood == .awake && !reduceMotion && !lowPowerMode
    }
}

public struct SnoozyStyle: Sendable {
    public let ink: CGColor
    public let dot: CGColor

    public init(ink: CGColor, dot: CGColor? = nil) {
        self.ink = ink
        self.dot = dot ?? ink
    }
}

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

    private static let defaultsKey = "snoozyLook"

    public init(defaults: UserDefaults) {
        self.init(storedValue: defaults.string(forKey: Self.defaultsKey))
    }

    public func save(to defaults: UserDefaults) {
        defaults.set(rawValue, forKey: Self.defaultsKey)
    }

    public var displayName: String {
        switch self {
        case .nightcap: "Nightcap"
        case .tvHead: "TV-head"
        case .catBot: "Cat-bot"
        case .bearBot: "Bear-bot"
        }
    }

    public func draw(
        in context: CGContext,
        mood: SnoozyMood,
        blinking: Bool = false,
        scale: CGFloat,
        style: SnoozyStyle
    ) {
        context.saveGState()
        defer { context.restoreGState() }
        context.scaleBy(x: scale, y: scale)
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        defer { context.endTransparencyLayer() }
        if self == .nightcap { context.translateBy(x: -0.4, y: 0) }
        context.setLineCap(.round)
        context.setLineJoin(.round)
        context.setFillColor(style.ink)
        context.setStrokeColor(style.ink)

        drawTop(in: context)
        context.addPath(SnoozyShapes.roundedRect(2, 8.4, 20, 14, 5.6))
        context.fillPath()
        erase(in: context) {
            context.addPath(SnoozyShapes.roundedRect(3.8, 10.2, 16.4, 10.4, 4))
            context.fillPath()
        }
        if self == .nightcap {
            erase(in: context) {
                stroke(SnoozyShapes.line(7, 9.2, 17, 9.2), width: 0.9, in: context)
            }
        }

        switch mood {
        case .awake where blinking:
            drawDashes(in: context)
        case .awake:
            drawEyes(radius: 3.05, in: context)
        case .needsYou:
            drawEyes(radius: 3.34, in: context)
            erase(in: context) { context.fillEllipse(in: SnoozyShapes.circle(21, 9.2, 3.35)) }
            context.setFillColor(style.dot)
            context.fillEllipse(in: SnoozyShapes.circle(21, 9.2, 2.2))
        case .paused:
            drawDashes(in: context)
            let slash = SnoozyShapes.line(3, 22.6, 21.6, 4.4)
            erase(in: context) { stroke(slash, width: 3.4, in: context) }
            stroke(slash, width: 1.6, in: context)
        case .asleep:
            stroke(SnoozyShapes.closedEyes, width: 1.45, in: context)
        }
    }

    private func drawEyes(radius: CGFloat, in context: CGContext) {
        for x: CGFloat in [8.85, 15.15] {
            context.fillEllipse(in: SnoozyShapes.circle(x, 15.3, radius))
            erase(in: context) { context.fillEllipse(in: SnoozyShapes.circle(x - 1, 14.2, 1)) }
        }
    }

    private func drawDashes(in context: CGContext) {
        stroke(SnoozyShapes.line(6.55, 15.3, 11.15, 15.3), width: 1.35, in: context)
        stroke(SnoozyShapes.line(12.85, 15.3, 17.45, 15.3), width: 1.35, in: context)
    }

    private func drawTop(in context: CGContext) {
        switch self {
        case .nightcap:
            context.addPath(SnoozyShapes.nightcap)
            context.fillPath()
            context.fillEllipse(in: SnoozyShapes.circle(22.5, 5.4, 1.9))
        case .tvHead:
            stroke(SnoozyShapes.antennas, width: 1.5, in: context)
            context.fillEllipse(in: SnoozyShapes.circle(8, 2.8, 1.6))
            context.fillEllipse(in: SnoozyShapes.circle(16, 2.8, 1.6))
        case .catBot:
            context.setLineWidth(1.2)
            context.addPath(SnoozyShapes.catEars)
            context.drawPath(using: .fillStroke)
        case .bearBot:
            context.fillEllipse(in: SnoozyShapes.circle(5.8, 7.6, 3.3))
            context.fillEllipse(in: SnoozyShapes.circle(18.2, 7.6, 3.3))
        }
    }

    private func stroke(_ path: CGPath, width: CGFloat, in context: CGContext) {
        context.setLineWidth(width)
        context.addPath(path)
        context.strokePath()
    }

    private func erase(in context: CGContext, _ draw: () -> Void) {
        context.saveGState()
        context.setBlendMode(.destinationOut)
        draw()
        context.restoreGState()
    }
}

public enum SnoozyHex {
    public static func channels(_ hex: Int) -> (red: CGFloat, green: CGFloat, blue: CGFloat) {
        (
            CGFloat((hex >> 16) & 0xFF) / 255,
            CGFloat((hex >> 8) & 0xFF) / 255,
            CGFloat(hex & 0xFF) / 255
        )
    }
}

private enum SnoozyShapes {
    static func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> CGRect {
        CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)
    }

    static func line(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat) -> CGPath {
        let path = CGMutablePath()
        path.addLines(between: [CGPoint(x: x1, y: y1), CGPoint(x: x2, y: y2)])
        return path
    }

    static var antennas: CGPath {
        let path = CGMutablePath()
        path.addLines(between: [CGPoint(x: 8.2, y: 3.2), CGPoint(x: 12, y: 8.6), CGPoint(x: 15.8, y: 3.2)])
        return path
    }

    static var closedEyes: CGPath {
        let path = CGMutablePath()
        for x: CGFloat in [6.45, 12.75] {
            path.move(to: CGPoint(x: x, y: 14.8))
            path.addQuadCurve(to: CGPoint(x: x + 4.8, y: 14.8), control: CGPoint(x: x + 2.4, y: 17.5))
        }
        return path
    }

    static var nightcap: CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 3.2, y: 9.4))
        path.addCurve(to: CGPoint(x: 12.2, y: 2.3), control1: CGPoint(x: 3.4, y: 4.4), control2: CGPoint(x: 7.6, y: 2.2))
        path.addCurve(to: CGPoint(x: 22.6, y: 5.4), control1: CGPoint(x: 16.4, y: 2.4), control2: CGPoint(x: 19.9, y: 3.5))
        path.addLine(to: CGPoint(x: 20.6, y: 9.4))
        path.closeSubpath()
        return path
    }

    static var catEars: CGPath {
        let path = CGMutablePath()
        path.addLines(between: [CGPoint(x: 4.2, y: 11), CGPoint(x: 5.6, y: 2.8), CGPoint(x: 11, y: 8.6)])
        path.closeSubpath()
        path.addLines(between: [CGPoint(x: 19.8, y: 11), CGPoint(x: 18.4, y: 2.8), CGPoint(x: 13, y: 8.6)])
        path.closeSubpath()
        return path
    }

    static func roundedRect(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ radius: CGFloat) -> CGPath {
        CGPath(
            roundedRect: CGRect(x: x, y: y, width: width, height: height),
            cornerWidth: radius, cornerHeight: radius, transform: nil
        )
    }
}
