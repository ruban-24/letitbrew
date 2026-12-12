import LetItBrewAppCore
import SwiftUI

struct MenuSkyBand: View {
    static let height: CGFloat = 112
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let sky = colorScheme == .dark ? Sky.dark : Sky.light
        SnoozyStaticArt(id: "menu-sky-\(colorScheme)") { context, size in
            sky.draw(in: &context, size: size)
        }
    }

    private struct Sky {
        let angle: Double
        let gradient: Gradient
        let glow: SkyGlow
        let cloudColor: Color
        let glintColor: Color

        static let light = Sky(
            angle: 24,
            gradient: Gradient(stops: [
                .init(color: Color(skyHex: 0xF8FAFE), location: 0),
                .init(color: Color(skyHex: 0xEBF2FD), location: 0.55),
                .init(color: Color(skyHex: 0xD8E9FF), location: 1),
            ]),
            glow: SkyGlow(
                center: CGPoint(x: 340, y: 85),
                radii: CGSize(width: 150, height: 66),
                stops: [(0xFFF1CA, 1, 0), (0xFFF1CA, 0, 0.96)]
            ),
            cloudColor: Color(skyHex: 0xFFFFFF),
            glintColor: Color(skyHex: 0x819DD2)
        )

        static let dark = Sky(
            angle: 140,
            gradient: Gradient(stops: [
                .init(color: Color(skyHex: 0x172341), location: 0),
                .init(color: Color(skyHex: 0x1A263F), location: 0.62),
                .init(color: Color(skyHex: 0x203451), location: 1),
            ]),
            glow: SkyGlow(
                center: CGPoint(x: 332, y: 72),
                radii: CGSize(width: 120, height: 80),
                stops: [(0x364E85, 1, 0), (0x364E85, 0, 0.94)]
            ),
            cloudColor: Color(skyHex: 0x324362),
            glintColor: Color(skyHex: 0xF9EDC3)
        )

        private static let glints: [SkySparkle] = [
            SkySparkle(x: 210, y: 32, radius: 3, opacity: 0.55),
            SkySparkle(x: 273, y: 22, radius: 5, opacity: 0.72),
            SkySparkle(x: 350, y: 62, radius: 4, opacity: 0.72),
            SkySparkle(x: 298, y: 61, radius: 3, opacity: 0.65),
        ]

        private static let points: [SkySparkle] = [
            SkySparkle(x: 175, y: 15, radius: 1, opacity: 0.65),
            SkySparkle(x: 248, y: 47, radius: 1.25, opacity: 0.7),
            SkySparkle(x: 306, y: 21, radius: 1, opacity: 0.7),
            SkySparkle(x: 326, y: 50, radius: 1, opacity: 0.75),
            SkySparkle(x: 282, y: 76, radius: 1, opacity: 0.7),
            SkySparkle(x: 369, y: 12, radius: 0.9, opacity: 0.65),
        ]

        private static let farCloud = Path { path in
            path.move(to: CGPoint(x: 0, y: 112))
            path.addLine(to: CGPoint(x: 245, y: 112))
            path.addQuadCurve(to: CGPoint(x: 308, y: 98), control: CGPoint(x: 276, y: 106))
            path.addQuadCurve(to: CGPoint(x: 332, y: 87), control: CGPoint(x: 314, y: 85))
            path.addCurve(
                to: CGPoint(x: 361, y: 79),
                control1: CGPoint(x: 339, y: 76),
                control2: CGPoint(x: 348, y: 73)
            )
            path.addQuadCurve(to: CGPoint(x: 380, y: 68), control: CGPoint(x: 372, y: 68))
            path.addLine(to: CGPoint(x: 380, y: 116))
            path.addLine(to: CGPoint(x: 0, y: 116))
            path.closeSubpath()
        }

        private static let nearCloud = Path { path in
            path.move(to: CGPoint(x: 0, y: 116))
            path.addLine(to: CGPoint(x: 272, y: 116))
            path.addQuadCurve(to: CGPoint(x: 338, y: 104), control: CGPoint(x: 315, y: 101))
            path.addCurve(
                to: CGPoint(x: 380, y: 95),
                control1: CGPoint(x: 350, y: 89),
                control2: CGPoint(x: 368, y: 91)
            )
            path.addLine(to: CGPoint(x: 380, y: 116))
            path.closeSubpath()
        }

        func draw(in context: inout GraphicsContext, size: CGSize) {
            let ends = gradientEnds(in: size)
            context.fill(
                Path(CGRect(origin: .zero, size: size)),
                with: .linearGradient(gradient, startPoint: ends.start, endPoint: ends.end)
            )
            glow.draw(in: context)
            for glint in Self.glints { glint.drawStar(in: context, color: glintColor) }
            for point in Self.points { point.drawPoint(in: context, color: glintColor) }
            var clouds = context
            clouds.translateBy(x: 0, y: size.height - MenuSkyBand.height)
            clouds.fill(Self.farCloud, with: .color(cloudColor.opacity(0.54)))
            clouds.fill(Self.nearCloud, with: .color(cloudColor.opacity(0.86)))
        }

        private func gradientEnds(in size: CGSize) -> (start: CGPoint, end: CGPoint) {
            let radians = angle * .pi / 180
            let direction = CGVector(dx: sin(radians), dy: -cos(radians))
            let reach = (abs(size.width * direction.dx) + abs(size.height * direction.dy)) / 2
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            return (
                CGPoint(x: center.x - direction.dx * reach, y: center.y - direction.dy * reach),
                CGPoint(x: center.x + direction.dx * reach, y: center.y + direction.dy * reach)
            )
        }
    }
}

struct NotchNightSky: View {
    static let size = CGSize(width: 560, height: 148)
    static let clearWidth: CGFloat = 344

    private static let glow = SkyGlow(
        center: CGPoint(x: 352.8, y: 35.84),
        radii: CGSize(width: 244, height: 112),
        stops: [(0x172957, 1, 0), (0x09122A, 1, 0.48), (0x09122A, 0, 1)]
    )

    private static let sparks: [SkySparkle] = [
        SkySparkle(x: 188, y: 11, radius: 3.7, opacity: 0.56),
        SkySparkle(x: 320, y: 24, radius: 3, opacity: 0.68),
        SkySparkle(x: 451, y: 22, radius: 5, opacity: 0.8),
        SkySparkle(x: 373, y: 60, radius: 3, opacity: 0.55),
    ]

    private static let points: [SkySparkle] = [
        SkySparkle(x: 139, y: 19, radius: 1, opacity: 0.5),
        SkySparkle(x: 254, y: 15, radius: 1.2, opacity: 0.46),
        SkySparkle(x: 284, y: 34, radius: 1, opacity: 0.55),
        SkySparkle(x: 346, y: 11, radius: 0.9, opacity: 0.6),
        SkySparkle(x: 432, y: 54, radius: 1, opacity: 0.5),
        SkySparkle(x: 476, y: 11, radius: 1.2, opacity: 0.6),
        SkySparkle(x: 299, y: 63, radius: 1, opacity: 0.4),
        SkySparkle(x: 483, y: 67, radius: 1, opacity: 0.5),
        SkySparkle(x: 219, y: 29, radius: 0.8, opacity: 0.54),
        SkySparkle(x: 356, y: 48, radius: 1, opacity: 0.45),
    ]

    private static let trail = Path { path in
        path.move(to: CGPoint(x: 270, y: 56))
        path.addQuadCurve(to: CGPoint(x: 454, y: 19), control: CGPoint(x: 369, y: 82))
    }

    private static let crescent = Path(ellipseIn: CGRect(x: 384.33, y: 13, width: 28, height: 28))
        .subtracting(Path(ellipseIn: CGRect(x: 389.32, y: 12.53, width: 24, height: 24)))

    var body: some View {
        SnoozyStaticArt(id: "notch-night-sky") { context, _ in
            Self.glow.draw(in: context)
            context.stroke(
                Self.trail,
                with: .color(Color(skyHex: 0xADBEE6).opacity(0.22)),
                style: StrokeStyle(lineWidth: 0.7, lineCap: .round, dash: [1, 4])
            )
            for spark in Self.sparks { spark.drawStar(in: context, color: Color(skyHex: 0xFFE393)) }
            for point in Self.points { point.drawPoint(in: context, color: .white) }
            context.fill(Self.crescent, with: .color(Color(skyHex: 0xFBE094)))
        }
        .frame(width: Self.size.width, height: Self.size.height)
    }
}

private struct SkyGlow {
    let center: CGPoint
    let radii: CGSize
    let stops: [(hex: UInt32, opacity: Double, location: CGFloat)]

    func draw(in context: GraphicsContext) {
        var glow = context
        glow.translateBy(x: center.x, y: center.y)
        glow.scaleBy(x: radii.width / radii.height, y: 1)
        let radius = radii.height
        glow.fill(
            Path(ellipseIn: CGRect(x: -radius, y: -radius, width: radius * 2, height: radius * 2)),
            with: .radialGradient(
                Gradient(stops: stops.map {
                    .init(color: Color(skyHex: $0.hex).opacity($0.opacity), location: $0.location)
                }),
                center: .zero,
                startRadius: 0,
                endRadius: radius
            )
        )
    }
}

private struct SkySparkle {
    let x: CGFloat
    let y: CGFloat
    let radius: CGFloat
    let opacity: Double

    private static let star = Path { path in
        path.move(to: CGPoint(x: 0, y: -1))
        path.addCurve(
            to: CGPoint(x: 0.8, y: 0),
            control1: CGPoint(x: 0.095, y: -0.28),
            control2: CGPoint(x: 0.22, y: -0.13)
        )
        path.addCurve(
            to: CGPoint(x: 0, y: 1),
            control1: CGPoint(x: 0.22, y: 0.13),
            control2: CGPoint(x: 0.095, y: 0.28)
        )
        path.addCurve(
            to: CGPoint(x: -0.8, y: 0),
            control1: CGPoint(x: -0.095, y: 0.28),
            control2: CGPoint(x: -0.22, y: 0.13)
        )
        path.addCurve(
            to: CGPoint(x: 0, y: -1),
            control1: CGPoint(x: -0.22, y: -0.13),
            control2: CGPoint(x: -0.095, y: -0.28)
        )
        path.closeSubpath()
    }

    func drawStar(in context: GraphicsContext, color: Color) {
        let placed = Self.star.applying(
            CGAffineTransform(translationX: x, y: y).scaledBy(x: radius, y: radius)
        )
        context.fill(placed, with: .color(color.opacity(opacity)))
    }

    func drawPoint(in context: GraphicsContext, color: Color) {
        let rect = CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)
        context.fill(Path(ellipseIn: rect), with: .color(color.opacity(opacity)))
    }
}

private extension Color {
    init(skyHex hex: UInt32) {
        let channels = SnoozyHex.channels(Int(hex))
        self.init(.sRGB, red: channels.red, green: channels.green, blue: channels.blue)
    }
}
