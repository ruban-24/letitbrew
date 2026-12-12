import LetItBrewAppCore
import SwiftUI

struct AvatarTile: View {
    let look: SnoozyLook
    let isSelected: Bool
    var variant = TileVariant.welcome
    let action: () -> Void

    private var isWelcome: Bool { variant == .welcome }

    var body: some View {
        Button(action: action) {
            VStack(spacing: isWelcome ? 2 : 0) {
                Spacer(minLength: 0)
                SnoozyRenderImage(.chooser(look))
                    .frame(width: isWelcome ? 92 : 72, height: isWelcome ? 92 : 72)
                Text(look.displayName)
                    .font(.system(size: isWelcome ? 12.5 : 12, weight: .semibold))
                    .foregroundStyle(SnoozyColors.ink)
                    .lineLimit(1)
                if !isWelcome {
                    HStack(spacing: 6) {
                        SnoozyFace(look: look, mood: .awake, size: 14)
                        SnoozyFace(look: look, mood: .asleep, size: 14)
                    }
                    .padding(.top, 4)
                    .accessibilityHidden(true)
                }
            }
            .padding(.bottom, isWelcome ? 10 : 8)
            .frame(width: isWelcome ? 118 : nil, height: isWelcome ? 132 : 112)
            .frame(maxWidth: isWelcome ? nil : .infinity)
            .tileBackground(isSelected: isSelected, variant: variant, cornerRadius: isWelcome ? 16 : 12)
            .overlay(alignment: .topTrailing) {
                if isWelcome, isSelected {
                    TileCheckBadge(isOn: true).padding(8)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(look.displayName)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
