import CoreGraphics

public enum FlaskGeometry {
    public static let canvas: CGFloat = 24
    public static let strokeWidth: CGFloat = 1.8

    public static let bodyTop: CGFloat = 7.65
    public static let bodyBottom: CGFloat = 21
    public static var bodyHeight: CGFloat { bodyBottom - bodyTop }

    private static let rimY: CGFloat = 2.5
    private static let rimLeft: CGFloat = 9
    private static let rimRight: CGFloat = 15
    private static let neckLeft: CGFloat = 9.75
    private static let neckRight: CGFloat = 14.25
    private static let footRadius: CGFloat = 3

    private static let footLeftX: CGFloat = {
        let run = 4.8 - neckLeft
        let rise = 16.6 - bodyTop
        return neckLeft + run * (bodyBottom - bodyTop) / rise
    }()

    private static let footRightX: CGFloat = canvas - footLeftX

    public static func outline(scale: CGFloat) -> CGPath {
        let path = CGMutablePath()
        path.move(to: point(rimLeft, rimY, scale))
        path.addLine(to: point(rimRight, rimY, scale))

        path.move(to: point(neckLeft, rimY, scale))
        path.addLine(to: point(neckLeft, bodyTop, scale))
        addFeet(to: path, scale: scale)
        path.addLine(to: point(neckRight, bodyTop, scale))
        path.addLine(to: point(neckRight, rimY, scale))
        return path
    }

    public static func body(scale: CGFloat) -> CGPath {
        let path = CGMutablePath()
        path.move(to: point(neckLeft, bodyTop, scale))
        addFeet(to: path, scale: scale)
        path.addLine(to: point(neckRight, bodyTop, scale))
        path.closeSubpath()
        return path
    }

    public static func surfaceY(level: CGFloat) -> CGFloat {
        bodyBottom - bodyHeight * min(max(level, 0), 1)
    }

    public static func draw(in context: CGContext, level: CGFloat, scale: CGFloat) {
        if level > 0 {
            context.saveGState()
            context.addPath(body(scale: scale))
            context.clip()
            let surface = surfaceY(level: level) * scale
            context.fill(CGRect(
                x: 0,
                y: surface,
                width: canvas * scale,
                height: bodyBottom * scale - surface
            ))
            context.restoreGState()
        }

        context.addPath(outline(scale: scale))
        context.setLineWidth(strokeWidth * scale)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        context.strokePath()
    }

    private static func addFeet(to path: CGMutablePath, scale: CGFloat) {
        path.addArc(
            tangent1End: point(footLeftX, bodyBottom, scale),
            tangent2End: point(footRightX, bodyBottom, scale),
            radius: footRadius * scale
        )
        path.addArc(
            tangent1End: point(footRightX, bodyBottom, scale),
            tangent2End: point(neckRight, bodyTop, scale),
            radius: footRadius * scale
        )
    }

    private static func point(_ x: CGFloat, _ y: CGFloat, _ scale: CGFloat) -> CGPoint {
        CGPoint(x: x * scale, y: y * scale)
    }
}
