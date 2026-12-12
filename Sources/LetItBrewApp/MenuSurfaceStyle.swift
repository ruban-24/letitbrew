import LetItBrewAppCore
import SwiftUI

extension SnoozyColors {
    static let menuTime = dynamic(light: 0x1F2A66, dark: 0xF6D36B)
    static let needsYouFill = dynamic(light: 0xFFF1E7, dark: 0x3A2A21)
    static let needsYouStroke = dynamic(light: 0xF2711C, dark: 0xF2711C, lightAlpha: 0x70 / 255, darkAlpha: 0x70 / 255)
    static let moonDotEdge = dynamic(light: 0xAF8613, dark: 0xAF8613, lightAlpha: 0x4D / 255, darkAlpha: 0x4D / 255)
    static let quietGrey = dynamic(light: 0x8993A8, dark: 0x8993A8)
    static let notchMuted = dynamic(light: 0xC3CBDF, dark: 0xC3CBDF)
    static let notchFaint = dynamic(light: 0xB2BDD2, dark: 0xB2BDD2)
    static let notchDetail = dynamic(light: 0xDCD4BC, dark: 0xDCD4BC)
    static let notchInk = dynamic(light: 0x1B2350, dark: 0x1B2350)
    static let notchTip = dynamic(light: 0x10131A, dark: 0x10131A)
    static let notchRule = Color.white.opacity(0x1F / 255)
    static let notchSetupFill = moon.opacity(0x15 / 255)
    static let notchSetupEdge = moon.opacity(0x55 / 255)
}

private struct MenuSurfaceKey: EnvironmentKey {
    static let defaultValue = MenuSurface.menu
}

private struct DismissMenuSurfaceKey: EnvironmentKey {
    static let defaultValue: (@MainActor () -> Void)? = nil
}

extension EnvironmentValues {
    var menuSurface: MenuSurface {
        get { self[MenuSurfaceKey.self] }
        set { self[MenuSurfaceKey.self] = newValue }
    }

    var dismissMenuSurface: (@MainActor () -> Void)? {
        get { self[DismissMenuSurfaceKey.self] }
        set { self[DismissMenuSurfaceKey.self] = newValue }
    }
}

struct StatusDot: View {
    let color: Color
    var size: CGFloat = 7

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

struct MoonDot: View {
    var glows = false

    var body: some View {
        StatusDot(color: SnoozyColors.moon)
            .overlay(Circle().strokeBorder(SnoozyColors.moonDotEdge, lineWidth: 0.5))
            .background {
                if glows {
                    Circle().fill(SnoozyColors.moon.opacity(0x38 / 255)).padding(-3)
                }
            }
    }
}

struct WarningSymbol: View {
    var body: some View {
        Image(systemName: "exclamationmark.triangle")
            .font(.system(size: 13, weight: .medium))
            .frame(width: 14, height: 14)
            .accessibilityHidden(true)
    }
}

struct AgentLogoStack: View {
    let toolIDs: [String]

    var body: some View {
        HStack(spacing: 2) {
            ForEach(toolIDs.prefix(3), id: \.self) { toolID in
                AgentLogoWell(toolID: toolID, side: 20)
            }
        }
        .accessibilityHidden(true)
    }
}

struct DurationChipStyle: ButtonStyle {
    let surface: MenuSurface
    var isSelected = false

    func makeBody(configuration: Configuration) -> some View {
        let isNotch = surface == .notch
        return configuration.label
            .font(.system(size: 12, weight: weight))
            .lineLimit(1)
            .foregroundStyle(foreground)
            .padding(.horizontal, isNotch ? 12 : 9)
            .frame(minWidth: isNotch ? 38 : nil, maxWidth: isNotch ? nil : .infinity)
            .frame(height: isNotch ? 26 : 24)
            .background(background, in: Capsule())
            .opacity(configuration.isPressed ? 0.7 : 1)
            .modifier(SnoozyFocusRing(shape: Capsule(), color: isNotch ? SnoozyColors.moon : SnoozyColors.accent))
            .contentShape(Capsule())
    }

    private var weight: Font.Weight {
        guard surface == .notch else { return .medium }
        return isSelected ? .bold : .regular
    }

    private var foreground: Color {
        switch (surface, isSelected) {
        case (.notch, true): SnoozyColors.notchInk
        case (.notch, false): .white
        case (.menu, true): SnoozyColors.buttonInk
        case (.menu, false): SnoozyColors.ink
        }
    }

    private var background: Color {
        switch (surface, isSelected) {
        case (.notch, true): SnoozyColors.moon
        case (.notch, false): SnoozyColors.notchButton
        case (.menu, true): SnoozyColors.button
        case (.menu, false): SnoozyColors.neutralButton
        }
    }
}

struct QuietButtonStyle: ButtonStyle {
    let surface: MenuSurface

    func makeBody(configuration: Configuration) -> some View {
        let isNotch = surface == .notch
        return configuration.label
            .font(.system(size: 12, weight: .semibold))
            .lineLimit(1)
            .foregroundStyle(isNotch ? SnoozyColors.notchMuted : SnoozyColors.secondaryText)
            .padding(.horizontal, 11)
            .frame(minHeight: isNotch ? 28 : 24)
            .opacity(configuration.isPressed ? 0.7 : 1)
            .modifier(SnoozyFocusRing(shape: Capsule(), color: isNotch ? SnoozyColors.moon : SnoozyColors.accent))
            .contentShape(Capsule())
    }
}
