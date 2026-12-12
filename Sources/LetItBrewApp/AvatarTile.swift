import LetItBrewAppCore
import SwiftUI

struct AvatarTile: View {
    let look: SnoozyLook
    let isSelected: Bool
    var variant = TileVariant.welcome
    let action: () -> Void

    private var isWelcome: Bool { variant == .welcome }
    private var artSide: CGFloat { isWelcome ? 100 : 64 }

    private var artInset: CGFloat {
        switch look {
        case .nightcap: 0
        case .tvHead: isWelcome ? 4 : 2
        case .catBot, .bearBot: isWelcome ? 6 : 4
        }
    }

    var body: some View {
        Button(action: action) {
            VStack(spacing: isWelcome ? 6 : 3) {
                SnoozyRenderImage(.chooser(look))
                    .padding(artInset)
                    .frame(width: artSide, height: artSide)
                    .shadow(color: TileStyle.artShadow, radius: 1.5, y: 3)
                Text(look.displayName)
                    .font(.system(size: isWelcome ? 13 : 12.5, weight: .semibold))
                    .foregroundStyle(SnoozyColors.ink)
                    .lineLimit(1)
                    .frame(height: 16)
                if !isWelcome {
                    HStack(spacing: 6) {
                        SnoozyFace(look: look, mood: .awake, size: 15, style: .menuBar)
                        SnoozyFace(look: look, mood: .asleep, size: 15, style: .menuBar)
                    }
                    .foregroundStyle(SnoozyColors.secondaryText)
                    .accessibilityHidden(true)
                }
            }
            .frame(width: isWelcome ? 120 : nil, height: isWelcome ? 144 : 116)
            .frame(maxWidth: isWelcome ? nil : .infinity)
            .tileBackground(isSelected: isSelected, variant: variant)
            .overlay(alignment: .topTrailing) {
                if isSelected {
                    TileCheckBadge(side: isWelcome ? 18 : 16).padding(isWelcome ? 9 : 8)
                }
            }
        }
        .buttonStyle(TileButtonStyle())
        .accessibilityLabel(look.displayName)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
