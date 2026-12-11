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

    public init(ink: CGColor, dot: CGColor) {
        self.ink = ink
        self.dot = dot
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
        if self == .nightcap { context.translateBy(x: -0.4, y: 0) }
        context.setLineCap(.round)
        context.setLineJoin(.round)
        context.setFillColor(style.ink)
        context.setStrokeColor(style.ink)

        drawTop(in: context)
        context.addPath(SnoozyShapes.roundedRect(2, 8.4, 20, 14, 5.6))
        context.fillPath()
        clear(SnoozyShapes.roundedRect(3.8, 10.2, 16.4, 10.4, 4), in: context)

        switch mood {
        case .awake where blinking:
            for x in Self.eyeCentres {
                context.addPath(SnoozyShapes.roundedRect(x - 3, Self.eyeY - 0.6, 6, 1.2, 0.6))
            }
            context.fillPath()
        case .awake:
            for x in Self.eyeCentres {
                context.fillEllipse(in: SnoozyShapes.circle(x, Self.eyeY, 3.05))
                clear(CGPath(ellipseIn: SnoozyShapes.circle(x - 1, Self.eyeY - 1.1, 0.95), transform: nil), in: context)
            }
        case .needsYou:
            for x in Self.eyeCentres {
                context.fillEllipse(in: SnoozyShapes.circle(x, Self.eyeY, 3.4))
                clear(CGPath(ellipseIn: SnoozyShapes.circle(x - 1.1, Self.eyeY - 1.2, 1.05), transform: nil), in: context)
            }
            clear(CGPath(ellipseIn: SnoozyShapes.circle(21.2, 9.2, 3.1), transform: nil), in: context)
            context.setFillColor(style.dot)
            context.fillEllipse(in: SnoozyShapes.circle(21.2, 9.2, 2.25))
        case .paused:
            for x in Self.eyeCentres {
                context.addPath(SnoozyShapes.roundedRect(x - 2.3, Self.eyeY - 0.6, 4.6, 1.2, 0.6))
            }
            context.fillPath()
            let slash = CGMutablePath()
            slash.move(to: CGPoint(x: 3, y: 22.6))
            slash.addLine(to: CGPoint(x: 21.6, y: 4.4))
            context.saveGState()
            context.setBlendMode(.clear)
            context.setLineWidth(3.2)
            context.addPath(slash)
            context.strokePath()
            context.restoreGState()
            context.setLineWidth(1.5)
            context.addPath(slash)
            context.strokePath()
        case .asleep:
            for x in Self.eyeCentres {
                context.move(to: CGPoint(x: x - 2.4, y: Self.eyeY - 0.5))
                context.addQuadCurve(
                    to: CGPoint(x: x + 2.4, y: Self.eyeY - 0.5),
                    control: CGPoint(x: x, y: Self.eyeY + 1.9)
                )
            }
            context.setLineWidth(1.25)
            context.strokePath()
        }
    }

    private func drawTop(in context: CGContext) {
        switch self {
        case .nightcap:
            context.addPath(SnoozyShapes.nightcap)
            context.fillPath()
            context.fillEllipse(in: SnoozyShapes.circle(22.5, 5.4, 1.9))
            let band = CGMutablePath()
            band.move(to: CGPoint(x: 5, y: 9.2))
            band.addLine(to: CGPoint(x: 19, y: 9.2))
            context.saveGState()
            context.setBlendMode(.clear)
            context.setLineCap(.butt)
            context.setLineWidth(0.9)
            context.addPath(band)
            context.strokePath()
            context.restoreGState()
        case .tvHead:
            let antennas = CGMutablePath()
            antennas.move(to: CGPoint(x: 12, y: 8.4))
            antennas.addLine(to: CGPoint(x: 8.2, y: 3.2))
            antennas.move(to: CGPoint(x: 12, y: 8.4))
            antennas.addLine(to: CGPoint(x: 15.8, y: 3.2))
            context.setLineWidth(1.5)
            context.addPath(antennas)
            context.strokePath()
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

    private static let eyeCentres: [CGFloat] = [8.85, 15.15]
    private static let eyeY: CGFloat = 15.3

    private func clear(_ path: CGPath, in context: CGContext) {
        context.saveGState()
        context.setBlendMode(.clear)
        context.addPath(path)
        context.fillPath()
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
