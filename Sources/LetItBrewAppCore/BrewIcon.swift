import CoreGraphics
import Foundation

public enum BrewIconState: Equatable, Sendable, CaseIterable {
    case idle
    case awake
    case needsYou
    case paused

    public static func resolve(
        isPaused: Bool,
        isKeepingAwake: Bool,
        isWaitingForYou: Bool
    ) -> BrewIconState {
        if isPaused { return .paused }
        if isWaitingForYou { return .needsYou }
        if isKeepingAwake { return .awake }
        return .idle
    }
}

public enum BrewIcon: String, Equatable, Sendable, CaseIterable {
    case flask
    case beerMug
    case coffee
    case kettle
    case cauldron

    public init(storedValue: String?) {
        self = storedValue.flatMap(Self.init(rawValue:)) ?? .flask
    }

    public var displayName: String {
        switch self {
        case .flask: "Flask"
        case .beerMug: "Beer mug"
        case .coffee: "Coffee"
        case .kettle: "Kettle"
        case .cauldron: "Cauldron"
        }
    }

    public static let frameInterval: Duration = .milliseconds(160)

    public func frameCount(
        for state: BrewIconState,
        reduceMotion: Bool,
        lowPowerMode: Bool
    ) -> Int {
        guard state == .awake, !reduceMotion, !lowPowerMode else { return 1 }
        return awakeFrameCount
    }

    public static func frame(after frame: Int, count: Int) -> Int {
        count > 1 ? (frame + 1) % count : 0
    }

    private var awakeFrameCount: Int {
        switch self {
        case .flask: FlaskIcon.awakeFrameCount
        case .beerMug, .coffee, .cauldron: VesselIcons.awakeFrameCount
        case .kettle: VesselIcons.kettleAwakeFrameCount
        }
    }

    public func draw(
        in context: CGContext,
        state: BrewIconState,
        frame: Int,
        scale: CGFloat,
        ink: CGColor,
        dot: CGColor
    ) {
        switch self {
        case .flask:
            FlaskIcon.draw(in: context, state: state, frame: frame, scale: scale, ink: ink, dot: dot)
        case .beerMug:
            VesselIcons.draw(frameCount: awakeFrameCount, VesselIcons.beerMug, in: context, state: state, frame: frame, scale: scale, ink: ink, dot: dot)
        case .coffee:
            VesselIcons.draw(frameCount: awakeFrameCount, VesselIcons.coffee, in: context, state: state, frame: frame, scale: scale, ink: ink, dot: dot)
        case .kettle:
            VesselIcons.draw(frameCount: awakeFrameCount, VesselIcons.kettle, in: context, state: state, frame: frame, scale: scale, ink: ink, dot: dot)
        case .cauldron:
            VesselIcons.draw(frameCount: awakeFrameCount, VesselIcons.cauldron, in: context, state: state, frame: frame, scale: scale, ink: ink, dot: dot)
        }
    }
}

enum FlaskIcon {
    static let awakeFrameCount = 9

    static let fillLevel: CGFloat = 0.62

    private static let bubbleXs: [CGFloat] = [11.3, 12.9, 12.1]
    private static let bubbleStartY: CGFloat = 19.4
    private static let bubbleEndY: CGFloat = 5.2
    private static let submergedRadius: CGFloat = 1.25
    private static let risenRadius: CGFloat = 0.8

    private static let dotCenter = CGPoint(x: 19.3, y: 4.7)
    private static let dotRadius: CGFloat = 3.4
    private static let dotGap: CGFloat = 1.3

    private static let slashStart = CGPoint(x: 3.5, y: 3.5)
    private static let slashEnd = CGPoint(x: 20.5, y: 20.5)

    static func draw(
        in context: CGContext,
        state: BrewIconState,
        frame: Int,
        scale: CGFloat,
        ink: CGColor,
        dot: CGColor
    ) {
        context.saveGState()
        defer { context.restoreGState() }
        context.setFillColor(ink)
        context.setStrokeColor(ink)

        switch state {
        case .idle:
            FlaskGeometry.draw(in: context, level: 0, scale: scale)
        case .awake:
            FlaskGeometry.draw(in: context, level: fillLevel, scale: scale)
            drawBubbles(in: context, frame: frame, scale: scale)
        case .needsYou:
            FlaskGeometry.draw(in: context, level: fillLevel, scale: scale)
            clearCircle(in: context, center: dotCenter, radius: dotRadius + dotGap, scale: scale)
            context.setFillColor(dot)
            context.fillEllipse(in: circle(dotCenter, dotRadius, scale))
        case .paused:
            FlaskGeometry.draw(in: context, level: 0, scale: scale)
            drawSlash(in: context, scale: scale)
        }
    }

    private static func drawBubbles(in context: CGContext, frame: Int, scale: CGFloat) {
        let surface = FlaskGeometry.surfaceY(level: fillLevel)
        let step = ((frame % awakeFrameCount) + awakeFrameCount) % awakeFrameCount
        for (index, x) in bubbleXs.enumerated() {
            let phase = (CGFloat(step) / CGFloat(awakeFrameCount)
                + CGFloat(index) / CGFloat(bubbleXs.count))
                .truncatingRemainder(dividingBy: 1)
            let y = bubbleStartY - (bubbleStartY - bubbleEndY) * phase
            let center = CGPoint(x: x, y: y)
            if y - submergedRadius > surface {
                clearCircle(in: context, center: center, radius: submergedRadius, scale: scale)
            } else if y + risenRadius < surface {
                context.fillEllipse(in: circle(center, risenRadius, scale))
            }
        }
    }

    private static func drawSlash(in context: CGContext, scale: CGFloat) {
        let slash = CGMutablePath()
        slash.move(to: CGPoint(x: slashStart.x * scale, y: slashStart.y * scale))
        slash.addLine(to: CGPoint(x: slashEnd.x * scale, y: slashEnd.y * scale))
        context.setLineCap(.round)

        context.saveGState()
        context.setBlendMode(.clear)
        context.setLineWidth(FlaskGeometry.strokeWidth * 2.6 * scale)
        context.addPath(slash)
        context.strokePath()
        context.restoreGState()

        context.setLineWidth(FlaskGeometry.strokeWidth * scale)
        context.addPath(slash)
        context.strokePath()
    }

    private static func clearCircle(in context: CGContext, center: CGPoint, radius: CGFloat, scale: CGFloat) {
        context.saveGState()
        context.setBlendMode(.clear)
        context.fillEllipse(in: circle(center, radius, scale))
        context.restoreGState()
    }

    private static func circle(_ center: CGPoint, _ radius: CGFloat, _ scale: CGFloat) -> CGRect {
        CGRect(
            x: (center.x - radius) * scale,
            y: (center.y - radius) * scale,
            width: radius * 2 * scale,
            height: radius * 2 * scale
        )
    }
}

public enum MenuBarToolTipCopy {
    public static func resolve(
        state: BrewIconState,
        workingCount: Int,
        waitingCount: Int,
        isKeepingAwake: Bool,
        idleReason: String
    ) -> String {
        switch state {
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
        case .idle:
            return idleReason
        }
    }
}
