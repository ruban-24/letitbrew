import LetItBrewAppCore
import SwiftUI

extension SnoozyColors {
    static let menuTime = dynamic(light: 0x1B2350, dark: 0xF6D36B)
    static let menuLine = dynamic(light: 0x1B2350, dark: 0xFFFFFF, lightAlpha: 0.09, darkAlpha: 0.1)
    static let chipFill = dynamic(light: 0x1F2A66, dark: 0xFFFFFF, lightAlpha: 0.07, darkAlpha: 0.1)
    static let rowTime = dynamic(light: 0x8A90AE, dark: 0x9095B5)
    static let needsYouFill = dynamic(light: 0xFFF1E6, dark: 0xF2711C, darkAlpha: 0.16)
    static let needsYouStroke = dynamic(light: 0xFAD2B2, dark: 0xF2711C, darkAlpha: 0.45)
    static let needsYouText = dynamic(light: 0xC4570F, dark: 0xF59A5C)
    static let workingGreen = dynamic(light: 0x2FB35A, dark: 0x3CC46A)
    static let setupYellow = dynamic(light: 0xE8B931, dark: 0xF6D36B)
    static let quietGrey = dynamic(light: 0x9AA0BC, dark: 0x9AA0BC)
    static let notchMuted = dynamic(light: 0xA9AECB, dark: 0xA9AECB)
    static let notchFaint = dynamic(light: 0x7E84A6, dark: 0x7E84A6)
    static let notchDetail = dynamic(light: 0xC9CCE0, dark: 0xC9CCE0)
    static let notchInk = dynamic(light: 0x1B2350, dark: 0x1B2350)
    static let notchSkyGlow = dynamic(light: 0x283478, dark: 0x283478, lightAlpha: 0.35, darkAlpha: 0.35)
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

struct SessionLogoTile: View {
    let toolID: String
    let side: CGFloat
    let surface: MenuSurface
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        AgentLogo(toolID: toolID)
            .frame(width: side * 0.76, height: side * 0.76)
            .frame(width: side, height: side)
            .background(
                RoundedRectangle(cornerRadius: side * 0.26, style: .continuous)
                    .fill(surface == .notch ? Color.white : SnoozyColors.logoChip)
            )
            .environment(\.colorScheme, surface == .notch ? .light : colorScheme)
    }
}

struct AgentLogoStack: View {
    let toolIDs: [String]

    var body: some View {
        HStack(spacing: -7) {
            ForEach(toolIDs.prefix(3), id: \.self) { toolID in
                AgentLogo(toolID: toolID)
                    .frame(width: 14, height: 14)
                    .frame(width: 20, height: 20)
                    .background(RoundedRectangle(cornerRadius: 5.6, style: .continuous).fill(.white))
                    .overlay(
                        RoundedRectangle(cornerRadius: 5.6, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.9), lineWidth: 1.5)
                    )
                    .environment(\.colorScheme, .light)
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
            .font(.system(size: 12, weight: isSelected && isNotch ? .bold : .medium))
            .lineLimit(1)
            .foregroundStyle(foreground)
            .padding(.horizontal, isNotch ? 11 : 10)
            .frame(height: isNotch ? 26 : 24)
            .background(background, in: Capsule())
            .opacity(configuration.isPressed ? 0.7 : 1)
            .contentShape(Capsule())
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
        case (.notch, false): Color.white.opacity(0.08)
        case (.menu, true): SnoozyColors.button
        case (.menu, false): SnoozyColors.chipFill
        }
    }
}

struct NotchPillButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12.5, weight: .semibold))
            .foregroundStyle(SnoozyColors.notchInk)
            .padding(.horizontal, 14)
            .frame(height: 28)
            .background(SnoozyColors.moon, in: Capsule())
            .opacity(configuration.isPressed ? 0.75 : 1)
            .contentShape(Capsule())
    }
}

struct NotchSwitchStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            Capsule()
                .fill(configuration.isOn ? SnoozyColors.moon : Color.white.opacity(0.2))
                .frame(width: 36, height: 21)
                .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                    Circle()
                        .fill(configuration.isOn ? SnoozyColors.notchInk : Color.white)
                        .padding(2)
                }
                .animation(.snappy(duration: 0.2), value: configuration.isOn)
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }
        }
    }
}
