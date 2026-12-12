import LetItBrewAppCore
import SwiftUI

struct SnoozySwitchStyle: ToggleStyle {
    var surface: MenuSurface?
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            Capsule()
                .fill(track(isOn: configuration.isOn))
                .overlay(Capsule().strokeBorder(.black.opacity(0.13), lineWidth: 0.5))
                .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                    Circle()
                        .fill(knob(isOn: configuration.isOn))
                        .shadow(color: .black.opacity(0.2), radius: 1.5, y: 1)
                        .padding(2)
                }
                .frame(width: 44, height: 20)
                .modifier(SnoozyFocusRing(shape: Capsule(), color: focusColor))
                .frame(width: 44, height: surface == .menu ? 24 : 28)
                .contentShape(Rectangle())
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.16), value: configuration.isOn)
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }
                .toggleStyle(.switch)
                .labelsHidden()
        }
    }

    private func track(isOn: Bool) -> Color {
        guard isEnabled else { return SnoozyColors.switchDisabled }
        guard isOn else { return SnoozyColors.switchOff }
        return surface == .notch ? SnoozyColors.moon : SnoozyColors.accent
    }

    private func knob(isOn: Bool) -> Color {
        guard isEnabled else { return SnoozyColors.switchDisabledKnob }
        return surface == .notch && isOn ? SnoozyColors.notchKnob : .white
    }

    private var focusColor: Color {
        surface == .notch ? SnoozyColors.moon : SnoozyColors.accent
    }
}

struct SnoozyButtonStyle: ButtonStyle {
    enum Kind {
        case primary
        case ghost
        case destructive
        case welcome
    }

    var kind = Kind.ghost
    var surface: MenuSurface?
    var fillsWidth = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .labelStyle(SnoozyButtonLabelStyle())
            .font(.system(size: kind == .welcome ? 14 : 12, weight: .semibold))
            .lineLimit(1)
            .padding(.horizontal, 13)
            .frame(minHeight: minHeight)
            .frame(maxWidth: fillsWidth || kind == .welcome ? .infinity : nil)
            .foregroundStyle(ink)
            .background {
                Capsule()
                    .fill(fill)
                    .shadow(color: shadow.color, radius: shadow.radius, y: shadow.y)
            }
            .overlay {
                if !isEnabled {
                    Capsule().strokeBorder(SnoozyColors.edge, lineWidth: 0.5)
                } else if isProminent {
                    Capsule().strokeBorder(
                        LinearGradient(colors: [.white.opacity(0.14), .clear], startPoint: .top, endPoint: .center),
                        lineWidth: 1
                    )
                }
            }
            .opacity(configuration.isPressed ? 0.75 : 1)
            .modifier(SnoozyFocusRing(shape: Capsule(), color: surface == .notch ? SnoozyColors.moon : SnoozyColors.accent))
            .contentShape(Capsule())
    }

    private var isProminent: Bool { kind == .primary || kind == .welcome }

    private var minHeight: CGFloat {
        if kind == .welcome { return 40 }
        return surface == .menu ? 24 : 28
    }

    private var fill: Color {
        guard isEnabled else { return SnoozyColors.inset }
        return switch kind {
        case .primary: SnoozyColors.button
        case .ghost: surface == .notch ? SnoozyColors.notchButton : SnoozyColors.neutralButton
        case .destructive: SnoozyColors.destructive
        case .welcome: SnoozyColors.navy
        }
    }

    private var ink: Color {
        guard isEnabled else { return SnoozyColors.secondaryText }
        return switch kind {
        case .primary: SnoozyColors.buttonInk
        case .ghost: surface == .notch ? .white : SnoozyColors.ink
        case .destructive, .welcome: .white
        }
    }

    private var shadow: (color: Color, radius: CGFloat, y: CGFloat) {
        guard isEnabled else { return (.clear, 0, 0) }
        return switch kind {
        case .primary: (SnoozyColors.buttonShadow, 1, 1)
        case .welcome: (SnoozyColors.welcomeButtonShadow, 4, 4)
        case .ghost, .destructive: (.clear, 0, 0)
        }
    }
}

private struct SnoozyButtonLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            configuration.icon
            configuration.title
        }
    }
}

struct SnoozyFocusRing<Outline: InsettableShape>: ViewModifier {
    let shape: Outline
    var color = SnoozyColors.accent
    @Environment(\.isFocused) private var isFocused

    func body(content: Content) -> some View {
        content.overlay {
            if isFocused {
                shape.inset(by: -4).strokeBorder(color, lineWidth: 2)
            }
        }
    }
}
