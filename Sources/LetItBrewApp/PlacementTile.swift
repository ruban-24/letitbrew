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
            VStack(alignment: .leading, spacing: isWelcome ? 8 : 6) {
                illustration
                    .frame(maxWidth: .infinity)
                    .frame(height: isWelcome ? 44 : 30)
                    .background(LinearGradient(
                        colors: [SnoozyColors.placementStripStart, SnoozyColors.placementStripEnd],
                        startPoint: .leading,
                        endPoint: .trailing
                    ))
                    .clipShape(RoundedRectangle(cornerRadius: isWelcome ? 8 : 7, style: .continuous))
                    .accessibilityHidden(true)
                HStack {
                    Text(home.displayName)
                        .font(.system(size: isWelcome ? 12.5 : 12, weight: .semibold))
                        .foregroundStyle(SnoozyColors.ink)
                    Spacer(minLength: 4)
                    if isWelcome, isSelected {
                        Image(systemName: "checkmark")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(SnoozyColors.accent)
                            .accessibilityHidden(true)
                    }
                }
            }
            .padding(isWelcome ? 10 : 8)
            .frame(width: isWelcome ? 228 : nil)
            .frame(maxWidth: isWelcome ? nil : .infinity)
            .tileBackground(isSelected: isSelected, variant: variant, cornerRadius: isWelcome ? 14 : 12)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(home.displayName)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder private var illustration: some View {
        switch home {
        case .notch:
            let shoulder: CGFloat = isWelcome ? 5 : 4
            ZStack(alignment: .trailing) {
                NotchIslandShape(shoulder: shoulder, cornerRadius: isWelcome ? 7 : 6)
                    .fill(SnoozyColors.notchBlack)
                SnoozyFace(look: look, mood: .awake, size: isWelcome ? 14 : 12, style: .onBlack)
                    .padding(.trailing, shoulder + (isWelcome ? 9 : 7))
            }
            .frame(width: isWelcome ? 120 : 100, height: isWelcome ? 22 : 18)
            .frame(maxHeight: .infinity, alignment: .top)
        case .menuBar:
            HStack(spacing: isWelcome ? 8 : 6) {
                SnoozyFace(look: look, mood: .awake, size: isWelcome ? 16 : 14)
                if isWelcome {
                    Image(systemName: "battery.75percent")
                        .font(.system(size: 12))
                    Text("7:02")
                        .font(.system(size: 11))
                }
            }
            .foregroundStyle(SnoozyColors.ink)
            .padding(.top, isWelcome ? 6 : 7)
            .padding(.trailing, 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
        }
    }
}
