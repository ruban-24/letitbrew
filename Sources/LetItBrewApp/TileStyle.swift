import SwiftUI

enum TileVariant {
    case welcome
    case settings
}

struct TileCheckBadge: View {
    let isOn: Bool

    var body: some View {
        ZStack {
            if isOn {
                Circle().fill(SnoozyColors.navy)
                Image(systemName: "checkmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.white)
            } else {
                Circle().strokeBorder(SnoozyColors.ink.opacity(0.25), lineWidth: 1.5)
            }
        }
        .frame(width: 18, height: 18)
        .accessibilityHidden(true)
    }
}

private struct TileBackground: ViewModifier {
    let isSelected: Bool
    let variant: TileVariant
    let cornerRadius: CGFloat

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background(shape.fill(fill))
            .overlay(shape.strokeBorder(
                isSelected ? SnoozyColors.navy : SnoozyColors.tileBorder,
                lineWidth: isSelected ? 2 : 1
            ))
            .contentShape(shape)
    }

    private var fill: Color {
        switch (variant, isSelected) {
        case (.welcome, true): SnoozyColors.tileSelected
        case (.welcome, false): SnoozyColors.tile
        case (.settings, true): SnoozyColors.settingsTileSelected
        case (.settings, false): .clear
        }
    }
}

extension View {
    func tileBackground(isSelected: Bool, variant: TileVariant, cornerRadius: CGFloat) -> some View {
        modifier(TileBackground(isSelected: isSelected, variant: variant, cornerRadius: cornerRadius))
    }
}
