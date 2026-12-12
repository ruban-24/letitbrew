import LetItBrewAppCore
import SwiftUI

struct PlacementTile: View {
    let home: SnoozyHome
    let look: SnoozyLook
    let isSelected: Bool
    var variant = TileVariant.welcome
    let action: () -> Void

    private var isWelcome: Bool { variant == .welcome }

    var body: some View {
        Button(action: action) {
            VStack(spacing: isWelcome ? 8 : 6) {
                illustration
                    .frame(maxWidth: .infinity)
                    .frame(height: isWelcome ? 46 : 34)
                    .background(TileStyle.strip)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .accessibilityHidden(true)
                HStack {
                    Text(home.displayName)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(SnoozyColors.ink)
                    Spacer(minLength: 4)
                    if isSelected { TileCheckBadge() }
                }
                .frame(height: 18)
                .padding(.horizontal, 2)
            }
            .padding(isWelcome ? 10 : 8)
            .frame(width: isWelcome ? 250 : nil)
            .frame(maxWidth: isWelcome ? nil : .infinity)
            .tileBackground(isSelected: isSelected, variant: variant)
        }
        .buttonStyle(TileButtonStyle())
        .accessibilityLabel(home.displayName)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder private var illustration: some View {
        switch home {
        case .notch:
            NotchIslandShape(shoulder: 5, cornerRadius: 7)
                .fill(SnoozyColors.notchBlack)
                .overlay(alignment: .trailing) {
                    SnoozyFace(look: look, mood: .awake, size: 15, style: .onBlack)
                        .padding(.trailing, 12)
                }
                .frame(width: 118, height: 22)
                .frame(maxHeight: .infinity, alignment: .top)
        case .menuBar:
            HStack(spacing: 7) {
                SnoozyFace(look: look, mood: .awake, size: 17)
                Image(systemName: "wifi")
                    .font(.system(size: 11, weight: .medium))
                Image(systemName: "battery.75percent")
                    .font(.system(size: 12))
                Text("7:02")
                    .font(.system(size: 11, weight: .medium))
            }
            .foregroundStyle(SnoozyColors.ink)
            .padding(.top, 4)
            .padding(.trailing, 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
        }
    }
}
