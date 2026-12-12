import SwiftUI

enum TileVariant {
    case welcome
    case settings
}

enum TileStyle {
    static let cornerRadius: CGFloat = 13
    static let artShadow = SnoozyColors.dynamic(light: 0x122453, dark: 0x122453, lightAlpha: 0x19 / 255, darkAlpha: 0x19 / 255)
    static let strip = LinearGradient(
        stops: [
            .init(color: SnoozyColors.dynamic(light: 0xB8D8F4, dark: 0x1A305B), location: 0),
            .init(color: SnoozyColors.dynamic(light: 0xDBE8FA, dark: 0x3D5C81), location: 0.65),
            .init(color: SnoozyColors.dynamic(light: 0xF9E7D5, dark: 0x76595A), location: 1),
        ],
        startPoint: UnitPoint(x: 0.02, y: -0.28),
        endPoint: UnitPoint(x: 0.98, y: 1.28)
    )

    fileprivate static let welcomeEdge = SnoozyColors.dynamic(light: 0x1B2350, dark: 0xFFFFFF, lightAlpha: 0x21 / 255, darkAlpha: 0x36 / 255)
    fileprivate static let welcomeShadow = SnoozyColors.dynamic(light: 0x10152E, dark: 0x080C25, lightAlpha: 0x08 / 255, darkAlpha: 0x1A / 255)
    fileprivate static let welcomeSelectedShadow = SnoozyColors.dynamic(light: 0x10152E, dark: 0x10152E, lightAlpha: 0x13 / 255, darkAlpha: 0x23 / 255)
}

struct TileCheckBadge: View {
    var side: CGFloat = 18

    var body: some View {
        ZStack {
            Circle().fill(SnoozyColors.button)
            Image(systemName: "checkmark")
                .font(.system(size: side * 0.56, weight: .bold))
                .foregroundStyle(SnoozyColors.buttonInk)
        }
        .frame(width: side, height: side)
        .accessibilityHidden(true)
    }
}

struct TileButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.75 : 1)
            .modifier(SnoozyFocusRing(shape: RoundedRectangle(cornerRadius: TileStyle.cornerRadius, style: .continuous)))
    }
}

private struct TileBackground: ViewModifier {
    let isSelected: Bool
    let variant: TileVariant
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: TileStyle.cornerRadius, style: .continuous)
        content
            .background(shape.fill(fill).shadow(color: shadow.color, radius: shadow.radius, y: shadow.y))
            .overlay(shape.strokeBorder(edge, lineWidth: edgeWidth))
            .contentShape(shape)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.16), value: isSelected)
    }

    private var fill: Color {
        switch (variant, isSelected) {
        case (.welcome, true): SnoozyColors.tileSelected
        case (.welcome, false): SnoozyColors.tile
        case (.settings, true): SnoozyColors.settingsTileSelected
        case (.settings, false): SnoozyColors.inset
        }
    }

    private var edge: Color {
        switch (variant, isSelected) {
        case (.welcome, true): SnoozyColors.button
        case (.welcome, false): TileStyle.welcomeEdge
        case (.settings, true): SnoozyColors.accent
        case (.settings, false): SnoozyColors.edge
        }
    }

    private var edgeWidth: CGFloat {
        if isSelected { return 2 }
        return variant == .welcome ? 0.7 : 0.5
    }

    private var shadow: (color: Color, radius: CGFloat, y: CGFloat) {
        switch (variant, isSelected) {
        case (.welcome, true): (TileStyle.welcomeSelectedShadow, 4, 3)
        case (.welcome, false): (TileStyle.welcomeShadow, 2.5, 2)
        case (.settings, true): (SnoozyColors.cardShadow, 2, 2)
        case (.settings, false): (.clear, 0, 0)
        }
    }
}

extension View {
    func tileBackground(isSelected: Bool, variant: TileVariant) -> some View {
        modifier(TileBackground(isSelected: isSelected, variant: variant))
    }
}
