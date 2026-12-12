import SwiftUI

struct SettingsScenery: View {
    enum Scene: String {
        case alerts
        case closedLid
        case closedLidAttention
    }

    let scene: Scene
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let scene = scene
        let isDark = colorScheme == .dark
        SnoozyStaticArt(id: "settings-\(scene.rawValue)-\(isDark ? "dark" : "light")") { context, size in
            Self.fill(scene, isDark: isDark, in: &context, size: size)
            for star in Self.stars(scene) {
                context.fill(Self.sparkle(star), with: .color(Self.starlight.opacity(star.opacity)))
            }
            for point in Self.points(scene) {
                let dot = CGRect(x: point.x - point.size, y: point.y - point.size, width: point.size * 2, height: point.size * 2)
                context.fill(Path(ellipseIn: dot), with: .color(.white.opacity(point.opacity)))
            }
            if scene == .alerts {
                context.fill(Self.backClouds, with: .color(.white.opacity(0.2)))
                context.fill(Self.frontClouds, with: .color(.white.opacity(0.27)))
            }
        }
    }

    private struct Light {
        let x: CGFloat
        let y: CGFloat
        let size: CGFloat
        let opacity: Double
    }

    private static let starlight = SettingsStyle.fixed(0xFFF9DA)

    private static func fill(_ scene: Scene, isDark: Bool, in context: inout GraphicsContext, size: CGSize) {
        let (angle, stops): (Double, [Gradient.Stop]) = switch (scene, isDark) {
        case (.alerts, false):
            (130, [.init(color: SettingsStyle.fixed(0xBCD9F8), location: 0), .init(color: SettingsStyle.fixed(0xE4EEF9), location: 0.55), .init(color: SettingsStyle.fixed(0xFFEAC8), location: 1)])
        case (.alerts, true):
            (140, [.init(color: SettingsStyle.fixed(0x101828), location: 0), .init(color: SettingsStyle.fixed(0x193758), location: 0.66), .init(color: SettingsStyle.fixed(0x6F5949), location: 1)])
        case (.closedLid, false):
            (115, [.init(color: SettingsStyle.fixed(0xDEEAFB), location: 0), .init(color: SettingsStyle.fixed(0xF5F9FF), location: 0.64), .init(color: SettingsStyle.fixed(0xFFF7E6), location: 1)])
        case (.closedLid, true):
            (120, [.init(color: SettingsStyle.fixed(0x172A4B), location: 0), .init(color: SettingsStyle.fixed(0x212D42), location: 0.68), .init(color: SettingsStyle.fixed(0x37362F), location: 1)])
        case (.closedLidAttention, false):
            (110, [.init(color: SettingsStyle.fixed(0xFFEDCA), location: 0), .init(color: SettingsStyle.fixed(0xFFFAEF), location: 1)])
        case (.closedLidAttention, true):
            (108, [.init(color: SettingsStyle.fixed(0x403520), location: 0), .init(color: SettingsStyle.fixed(0x2F2D29), location: 1)])
        }
        let radians = angle * .pi / 180
        let reach = (abs(size.width * sin(radians)) + abs(size.height * cos(radians))) / 2
        let offset = CGSize(width: sin(radians) * reach, height: -cos(radians) * reach)
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        context.fill(
            Path(CGRect(origin: .zero, size: size)),
            with: .linearGradient(
                Gradient(stops: stops),
                startPoint: CGPoint(x: center.x - offset.width, y: center.y - offset.height),
                endPoint: CGPoint(x: center.x + offset.width, y: center.y + offset.height)
            )
        )
    }

    private static func stars(_ scene: Scene) -> [Light] {
        switch scene {
        case .alerts:
            [
                Light(x: 38, y: 32, size: 5, opacity: 0.92), Light(x: 93, y: 54, size: 3, opacity: 0.95),
                Light(x: 508, y: 23, size: 4, opacity: 0.95), Light(x: 540, y: 65, size: 5, opacity: 0.95),
                Light(x: 580, y: 35, size: 2.5, opacity: 0.9),
            ]
        case .closedLid, .closedLidAttention:
            [
                Light(x: 38, y: 39, size: 5, opacity: 0.9), Light(x: 153, y: 78, size: 3, opacity: 0.95),
                Light(x: 76, y: 66, size: 3.3, opacity: 0.86),
            ]
        }
    }

    private static func points(_ scene: Scene) -> [Light] {
        switch scene {
        case .alerts:
            [
                Light(x: 71, y: 26, size: 1.25, opacity: 0.85), Light(x: 110, y: 75, size: 1, opacity: 0.88),
                Light(x: 519, y: 69, size: 1.2, opacity: 0.8), Light(x: 568, y: 73, size: 1.5, opacity: 0.95),
                Light(x: 16, y: 57, size: 1.3, opacity: 0.9), Light(x: 91, y: 14, size: 1, opacity: 0.9),
            ]
        case .closedLid, .closedLidAttention:
            [
                Light(x: 148, y: 26, size: 1.5, opacity: 0.73), Light(x: 56, y: 75, size: 1.3, opacity: 0.75),
                Light(x: 164, y: 48, size: 0.9, opacity: 0.81),
            ]
        }
    }

    private static func sparkle(_ star: Light) -> Path {
        Path { path in
            path.move(to: CGPoint(x: 0, y: -1))
            path.addCurve(to: CGPoint(x: 0.8, y: 0), control1: CGPoint(x: 0.095, y: -0.28), control2: CGPoint(x: 0.22, y: -0.13))
            path.addCurve(to: CGPoint(x: 0, y: 1), control1: CGPoint(x: 0.22, y: 0.13), control2: CGPoint(x: 0.095, y: 0.28))
            path.addCurve(to: CGPoint(x: -0.8, y: 0), control1: CGPoint(x: -0.095, y: 0.28), control2: CGPoint(x: -0.22, y: 0.13))
            path.addCurve(to: CGPoint(x: 0, y: -1), control1: CGPoint(x: -0.22, y: -0.13), control2: CGPoint(x: -0.095, y: -0.28))
        }
        .applying(CGAffineTransform(translationX: star.x, y: star.y).scaledBy(x: star.size, y: star.size))
    }

    private static let backClouds = Path { path in
        path.move(to: CGPoint(x: 0, y: 75))
        path.addQuadCurve(to: CGPoint(x: 46, y: 80), control: CGPoint(x: 26, y: 59))
        path.addQuadCurve(to: CGPoint(x: 90, y: 93), control: CGPoint(x: 72, y: 73))
        path.addQuadCurve(to: CGPoint(x: 126, y: 102), control: CGPoint(x: 113, y: 86))
        path.addLine(to: CGPoint(x: 0, y: 102))
        path.closeSubpath()
        path.move(to: CGPoint(x: 485, y: 102))
        path.addQuadCurve(to: CGPoint(x: 527, y: 90), control: CGPoint(x: 511, y: 81))
        path.addQuadCurve(to: CGPoint(x: 573, y: 83), control: CGPoint(x: 551, y: 73))
        path.addQuadCurve(to: CGPoint(x: 612, y: 67), control: CGPoint(x: 590, y: 62))
        path.addLine(to: CGPoint(x: 612, y: 102))
        path.closeSubpath()
    }

    private static let frontClouds = Path { path in
        path.move(to: CGPoint(x: 0, y: 85))
        path.addQuadCurve(to: CGPoint(x: 48, y: 92), control: CGPoint(x: 24, y: 72))
        path.addQuadCurve(to: CGPoint(x: 87, y: 102), control: CGPoint(x: 69, y: 87))
        path.addLine(to: CGPoint(x: 0, y: 102))
        path.closeSubpath()
        path.move(to: CGPoint(x: 535, y: 102))
        path.addQuadCurve(to: CGPoint(x: 577, y: 96), control: CGPoint(x: 554, y: 84))
        path.addQuadCurve(to: CGPoint(x: 612, y: 80), control: CGPoint(x: 590, y: 76))
        path.addLine(to: CGPoint(x: 612, y: 102))
        path.closeSubpath()
    }
}
