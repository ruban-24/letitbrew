#if DEBUG
import LetItBrewAppCore
import SwiftUI

struct IconGridDesignPreview: View {
    private struct Expression: Identifiable {
        let id: String
        let mood: SnoozyMood
        var blinking = false
    }

    private let expressions = [
        Expression(id: "Awake", mood: .awake),
        Expression(id: "Needs you", mood: .needsYou),
        Expression(id: "Can sleep", mood: .asleep),
        Expression(id: "Paused", mood: .paused),
        Expression(id: "Blink", mood: .awake, blinking: true),
    ]
    private let day = [
        SnoozyColors.dynamic(light: 0xCFE5F6, dark: 0xCFE5F6),
        SnoozyColors.dynamic(light: 0xFAEBDC, dark: 0xFAEBDC),
    ]
    private let night = [
        SnoozyColors.dynamic(light: 0x121C36, dark: 0x121C36),
        SnoozyColors.dynamic(light: 0x283A58, dark: 0x283A58),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("Menu bar faces")
                    .font(.system(size: 22, weight: .bold))
                    .tracking(-0.55)
                    .foregroundStyle(SnoozyColors.ink)
                Spacer()
                Text("Monochrome template · 24-unit grid")
                    .font(.system(size: 13))
                    .foregroundStyle(SnoozyColors.secondaryText)
            }
            .padding(.bottom, 22)

            Grid(horizontalSpacing: 10, verticalSpacing: 10) {
                GridRow {
                    Color.clear.frame(width: 108, height: 17)
                    ForEach(expressions) { columnTitle($0.id, width: 120) }
                    columnTitle("Menu bar · 18 pt", width: 208)
                }
                ForEach(SnoozyLook.allCases, id: \.self) { look in
                    GridRow {
                        Text(look.displayName)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(SnoozyColors.ink)
                            .frame(width: 108, alignment: .leading)
                        ForEach(expressions) { sample(look, $0) }
                        VStack(spacing: 6) {
                            rail(look, colours: day, ink: SnoozyColors.dynamic(light: 0x111624, dark: 0x111624))
                            rail(look, colours: night, ink: .white)
                        }
                    }
                }
            }

            Text("Only the awake face blinks. Each blink lasts 150 ms, with 4 to 6 seconds between blinks.")
                .font(.system(size: 12))
                .foregroundStyle(SnoozyColors.secondaryText)
                .padding(.top, 18)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 32)
        .padding(.vertical, 28)
        .frame(width: 1040, height: 607)
        .background(SnoozyColors.window)
    }

    private func columnTitle(_ title: String, width: CGFloat) -> some View {
        Text(title)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(SnoozyColors.secondaryText)
            .frame(width: width)
    }

    private func sample(_ look: SnoozyLook, _ expression: Expression) -> some View {
        face(look, expression, side: 64)
            .foregroundStyle(SnoozyColors.ink)
            .frame(width: 120, height: 102)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(SnoozyColors.card))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(SnoozyColors.edge, lineWidth: 0.5))
    }

    private func rail(_ look: SnoozyLook, colours: [Color], ink: Color) -> some View {
        HStack(spacing: 0) {
            ForEach(expressions) {
                face(look, $0, side: 18).frame(maxWidth: .infinity)
            }
        }
        .foregroundStyle(ink)
        .frame(width: 208, height: 40)
        .background(
            LinearGradient(colors: colours, startPoint: .leading, endPoint: .trailing),
            in: RoundedRectangle(cornerRadius: 9, style: .continuous)
        )
    }

    private func face(_ look: SnoozyLook, _ expression: Expression, side: CGFloat) -> some View {
        Image(nsImage: SnoozyImages.image(
            look: look,
            mood: expression.mood,
            blinking: expression.blinking,
            side: side,
            style: .menuBar
        ))
    }
}
#endif
