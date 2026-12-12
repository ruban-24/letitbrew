import LetItBrewAppCore
import SwiftUI

struct PillowSky: View {
    enum Scene: String {
        case starry
        case quiet
        case moonless
    }

    let scene: Scene
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let isDark = colorScheme == .dark
        SnoozyStaticArt(id: "pillow-sky-\(scene.rawValue)-\(isDark)") { context, size in
            Self.draw(scene, isDark: isDark, in: context, window: Path(CGRect(origin: .zero, size: size)))
        }
    }

    private static func draw(_ scene: Scene, isDark: Bool, in context: GraphicsContext, window: Path) {
        func fill(_ path: Path, _ gradient: SkyGradient) {
            gradient.fill(path, isDark: isDark, in: context)
        }

        fill(window, .dusk)
        fill(window, .air)
        fill(window, .horizon)
        if scene != .moonless {
            fill(window, .moonlight)
            fill(SkyShape.crescent, .wax)
        }
        for star in scene == .quiet ? SkyStar.everywhere : SkyStar.everywhere + SkyStar.openSkyOnly {
            star.draw(in: context)
        }
        fill(SkyShape.farCloud, .far)
        fill(SkyShape.middleCloud, .middle)
        fill(SkyShape.middleCloud, .glint)
        fill(SkyShape.nearCloud, .near)
        fill(window, .veil)
    }
}

private struct SkyGradient {
    typealias Stop = (location: CGFloat, hex: Int, opacity: Double)

    enum Geometry {
        case linear(from: CGPoint, to: CGPoint)
        case radial(center: CGPoint, radii: CGSize)
    }

    let geometry: Geometry
    let light: [Stop]
    let dark: [Stop]

    func fill(_ path: Path, isDark: Bool, in context: GraphicsContext) {
        let gradient = Gradient(stops: (isDark ? dark : light).map {
            .init(color: .sky($0.hex, opacity: $0.opacity), location: $0.location)
        })
        switch geometry {
        case .linear(let start, let end):
            context.fill(path, with: .linearGradient(gradient, startPoint: start, endPoint: end))
        case .radial(let center, let radii):
            var layer = context
            layer.clip(to: path)
            layer.translateBy(x: center.x, y: center.y)
            layer.scaleBy(x: radii.width, y: radii.height)
            layer.fill(
                Path(ellipseIn: CGRect(x: -1, y: -1, width: 2, height: 2)),
                with: .radialGradient(gradient, center: .zero, startRadius: 0, endRadius: 1)
            )
        }
    }

    static let dusk = SkyGradient(
        geometry: .linear(from: CGPoint(x: 0, y: 0), to: CGPoint(x: 0, y: 580)),
        light: [(0, 0x8997E8, 1), (0.28, 0xBCC6FC, 1), (0.51, 0xE3E2FF, 1), (0.7, 0xFFE4EA, 1), (0.87, 0xFFDBBC, 1), (1, 0xFFEDF1, 1)],
        dark: [(0, 0x0C123A, 1), (0.28, 0x24316E, 1), (0.52, 0x393D7B, 1), (0.74, 0x49417D, 1), (0.815, 0x876C9F, 1), (0.9, 0xD28CAA, 1), (1, 0x9783BD, 1)]
    )
    static let air = SkyGradient(
        geometry: .radial(center: CGPoint(x: 305, y: 151), radii: CGSize(width: 237, height: 215)),
        light: [(0, 0xFFF4F4, 0.94), (0.48, 0xFFEEF5, 0.46), (1, 0xFFEEF5, 0)],
        dark: [(0, 0x849AFF, 0.64), (0.48, 0x7289ED, 0.43), (1, 0x697AEA, 0)]
    )
    static let horizon = SkyGradient(
        geometry: .radial(center: CGPoint(x: 310, y: 536), radii: CGSize(width: 364, height: 116)),
        light: [(0, 0xFFF9DA, 1), (0.53, 0xFFF2D7, 0.74), (1, 0xFFF2D7, 0)],
        dark: [(0, 0xFFD5B9, 1), (0.5, 0xFFC5BB, 0.52), (1, 0xFFC5BB, 0)]
    )
    static let moonlight = SkyGradient(
        geometry: .radial(center: CGPoint(x: 599, y: 58), radii: CGSize(width: 65, height: 65)),
        light: [(0, 0xFFF1C6, 0.58), (0.4, 0xFFF1C6, 0.24), (1, 0xFFF1C6, 0)],
        dark: [(0, 0xF6D36B, 0.35), (0.4, 0xF6D36B, 0.13), (1, 0xF6D36B, 0)]
    )
    static let wax = SkyGradient(
        geometry: .linear(from: CGPoint(x: 590, y: 40), to: CGPoint(x: 606, y: 76)),
        light: [(0, 0xFFFDE9, 1), (0.44, 0xFFF4BF, 1), (1, 0xF6D36B, 1)],
        dark: [(0, 0xFFF9D8, 1), (0.44, 0xFFE598, 1), (1, 0xF6D36B, 1)]
    )
    static let far = SkyGradient(
        geometry: .linear(from: CGPoint(x: 0, y: 414), to: CGPoint(x: 0, y: 544)),
        light: [(0, 0xFFF7F4, 1), (0.46, 0xF8D9EB, 1), (1, 0xFFC9E5, 1)],
        dark: [(0, 0xA195D2, 1), (0.45, 0xE7A6BB, 1), (1, 0x836AA2, 1)]
    )
    static let middle = SkyGradient(
        geometry: .linear(from: CGPoint(x: 0, y: 447), to: CGPoint(x: 0, y: 565)),
        light: [(0, 0xFFFDF8, 1), (0.35, 0xFFE8EF, 1), (0.7, 0xD8CCFA, 1), (1, 0xA8ACEB, 1)],
        dark: [(0, 0xFFCCCB, 1), (0.18, 0xBE97CD, 1), (0.54, 0x7765AA, 1), (1, 0x343571, 1)]
    )
    static let glint = SkyGradient(
        geometry: .radial(center: CGPoint(x: 316, y: 515), radii: CGSize(width: 265, height: 113)),
        light: [(0, 0xFFFEF4, 1), (0.59, 0xFFF2D5, 0.85), (1, 0xFFF2D5, 0)],
        dark: [(0, 0xFFE2BD, 1), (0.59, 0xFFC4B1, 0.58), (1, 0xFFC4B1, 0)]
    )
    static let near = SkyGradient(
        geometry: .linear(from: CGPoint(x: 0, y: 495), to: CGPoint(x: 0, y: 589)),
        light: [(0, 0xFFF7F0, 1), (0.45, 0xEAE2FF, 1), (1, 0xB4BEF5, 1)],
        dark: [(0, 0xAF98D6, 1), (0.38, 0x57569F, 1), (1, 0x171E52, 1)]
    )
    static let veil = SkyGradient(
        geometry: .radial(center: CGPoint(x: 317, y: 564), radii: CGSize(width: 244, height: 128)),
        light: [(0, 0xFFF5E4, 1), (0.45, 0xFFF3EA, 0.93), (1, 0xFFEEE5, 0)],
        dark: [(0, 0xC4B5DF, 1), (0.42, 0xC5AAD5, 0.9), (1, 0xCBA4D3, 0)]
    )
}

private struct SkyStar {
    enum Shape {
        case spark
        case round
    }

    let shape: Shape
    let x: CGFloat
    let y: CGFloat
    let scale: CGFloat
    let opacity: Double

    func draw(in context: GraphicsContext) {
        var layer = context
        layer.translateBy(x: x, y: y)
        layer.scaleBy(x: scale, y: scale)
        switch shape {
        case .spark:
            layer.fill(SkyShape.spark, with: .color(.sky(0xFFF9DA, opacity: opacity)))
        case .round:
            layer.fill(
                Path(ellipseIn: CGRect(x: -1, y: -1, width: 2, height: 2)),
                with: .color(.sky(0xFFFFFF, opacity: opacity))
            )
        }
    }

    static let everywhere: [SkyStar] = [
        .init(shape: .spark, x: 39, y: 146, scale: 7, opacity: 0.92),
        .init(shape: .spark, x: 406, y: 30, scale: 4, opacity: 0.87),
        .init(shape: .spark, x: 548, y: 36, scale: 4.5, opacity: 0.88),
        .init(shape: .spark, x: 606, y: 202, scale: 5.5, opacity: 0.96),
        .init(shape: .round, x: 167, y: 36, scale: 1, opacity: 0.8),
        .init(shape: .round, x: 62, y: 228, scale: 1.4, opacity: 0.83),
        .init(shape: .round, x: 37, y: 91, scale: 1, opacity: 0.84),
        .init(shape: .round, x: 221, y: 33, scale: 1.3, opacity: 0.98),
        .init(shape: .round, x: 594, y: 130, scale: 1.35, opacity: 0.98),
        .init(shape: .round, x: 620, y: 34, scale: 1, opacity: 0.9),
    ]
    static let openSkyOnly: [SkyStar] = [
        .init(shape: .spark, x: 127, y: 77, scale: 9, opacity: 1),
        .init(shape: .spark, x: 176, y: 174, scale: 5, opacity: 0.96),
        .init(shape: .spark, x: 507, y: 152, scale: 8, opacity: 1),
        .init(shape: .round, x: 87, y: 100, scale: 1.5, opacity: 0.92),
        .init(shape: .round, x: 199, y: 99, scale: 1.6, opacity: 0.84),
        .init(shape: .round, x: 119, y: 195, scale: 1, opacity: 0.8),
        .init(shape: .round, x: 463, y: 58, scale: 1.5, opacity: 0.9),
        .init(shape: .round, x: 517, y: 100, scale: 1.2, opacity: 0.86),
        .init(shape: .round, x: 555, y: 183, scale: 1.5, opacity: 0.88),
        .init(shape: .round, x: 464, y: 212, scale: 1, opacity: 0.98),
    ]
}

private enum SkyShape {
    static let crescent = outline(from: CGPoint(x: 595, y: 40.45), [
        [591.88, 46.65, 592.98, 54.14, 597.75, 59.19],
        [602.51, 64.24, 609.93, 65.76, 616.3, 63],
        [613.86, 71.43, 605.7, 76.87, 596.98, 75.88],
        [588.26, 74.9, 581.53, 67.76, 581.04, 59],
        [580.55, 50.24, 586.45, 42.4, 595, 40.45],
    ])

    static let spark = outline(from: CGPoint(x: 0, y: -1), [
        [0.095, -0.28, 0.22, -0.13, 0.8, 0],
        [0.22, 0.13, 0.095, 0.28, 0, 1],
        [-0.095, 0.28, -0.22, 0.13, -0.8, 0],
        [-0.22, -0.13, -0.095, -0.28, 0, -1],
    ])

    static let farCloud = outline(from: CGPoint(x: 0, y: 415), [
        [28, 407, 57, 423, 65, 449],
        [84, 443, 111, 450, 118, 464],
        [144, 446, 167, 459, 177, 479],
        [204, 474, 218, 484, 225, 506],
        [284, 544, 363, 537, 419, 512],
        [425, 488, 453, 470, 473, 480],
        [483, 461, 500, 451, 524, 465],
        [533, 439, 555, 428, 579, 435],
        [595, 408, 619, 404, 640, 408],
    ], reachesFloor: true)

    static let middleCloud = outline(from: CGPoint(x: 0, y: 468), [
        [16, 460, 33, 461, 47, 471],
        [61, 449, 87, 437, 112, 445],
        [135, 451, 148, 467, 153, 491],
        [169, 492, 178, 509, 178, 520],
        [210, 510, 241, 523, 256, 543],
        [303, 554, 345, 562, 372, 536],
        [399, 512, 431, 510, 458, 524],
        [461, 508, 469, 495, 487, 493],
        [493, 475, 518, 458, 550, 470],
        [568, 427, 617, 429, 640, 447],
    ], reachesFloor: true)

    static let nearCloud = outline(from: CGPoint(x: 0, y: 499), [
        [29, 489, 54, 501, 64, 520],
        [90, 505, 123, 515, 135, 539],
        [152, 534, 178, 542, 185, 556],
        [216, 539, 240, 554, 255, 573],
        [281, 583, 374, 588, 393, 565],
        [400, 555, 413, 548, 431, 555],
        [443, 538, 467, 533, 483, 540],
        [498, 521, 519, 517, 541, 523],
        [549, 501, 584, 491, 604, 509],
        [615, 499, 628, 495, 640, 495],
    ], reachesFloor: true)

    private static func outline(from start: CGPoint, _ curves: [[CGFloat]], reachesFloor: Bool = false) -> Path {
        var path = Path()
        path.move(to: start)
        for curve in curves {
            path.addCurve(
                to: CGPoint(x: curve[4], y: curve[5]),
                control1: CGPoint(x: curve[0], y: curve[1]),
                control2: CGPoint(x: curve[2], y: curve[3])
            )
        }
        if reachesFloor {
            path.addLine(to: CGPoint(x: 640, y: 580))
            path.addLine(to: CGPoint(x: 0, y: 580))
        }
        path.closeSubpath()
        return path
    }
}

private extension Color {
    static func sky(_ hex: Int, opacity: Double) -> Color {
        let channels = SnoozyHex.channels(hex)
        return Color(.sRGB, red: channels.red, green: channels.green, blue: channels.blue, opacity: opacity)
    }
}
