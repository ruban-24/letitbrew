import LetItBrewAppCore
import SwiftUI

struct AppearanceSettingsSection: View {
    @Binding var selection: SnoozyLook
    @Binding var home: SnoozyHome
    let notchAvailable: Bool

    var body: some View {
        SettingsGroup(title: "Appearance") {
            VStack(alignment: .leading, spacing: 8) {
                Text("Avatar")
                    .settingsType(12.5, .semibold, lineSpacing: 2)
                    .foregroundStyle(SnoozyColors.ink)
                SnoozyLookPicker(selection: $selection, variant: .settings)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 11)

            SettingsRowDivider()

            SnoozyHomePicker(
                home: $home,
                look: selection,
                notchAvailable: notchAvailable,
                variant: .settings
            )
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
        }
    }
}

struct SnoozyLookPicker: View {
    @Binding var selection: SnoozyLook
    var variant = TileVariant.welcome

    var body: some View {
        HStack(spacing: variant == .welcome ? 12 : 10) {
            ForEach(SnoozyLook.allCases, id: \.self) { look in
                AvatarTile(look: look, isSelected: look == selection, variant: variant) {
                    selection = look
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Avatar")
    }
}

struct SnoozyHomePicker: View {
    @Binding var home: SnoozyHome
    let look: SnoozyLook
    let notchAvailable: Bool
    var variant = TileVariant.welcome

    var body: some View {
        VStack(alignment: variant == .welcome ? .center : .leading, spacing: variant == .welcome ? 6 : 8) {
            Text("Show Snoozy in")
                .font(.system(size: 12.5, weight: .semibold))
                .padding(.vertical, variant == .welcome ? 0 : 1)
                .foregroundStyle(variant == .welcome ? SnoozyColors.secondaryText : SnoozyColors.ink)
            HStack(spacing: variant == .welcome ? 14 : 10) {
                ForEach([SnoozyHome.notch, .menuBar], id: \.self) { option in
                    PlacementTile(home: option, look: look, isSelected: option == home, variant: variant) {
                        home = option
                    }
                    .disabled(option == .notch && !notchAvailable && home == .menuBar)
                    .opacity(option == .notch && !notchAvailable && home == .menuBar ? 0.5 : 1)
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Show Snoozy in")
            if !notchAvailable {
                Text("Only on a Mac with a notch, while its built-in screen is on.")
                    .font(variant == .welcome ? .system(size: 11) : .system(size: 12))
                    .foregroundStyle(variant == .welcome ? AnyShapeStyle(.secondary) : AnyShapeStyle(SnoozyColors.secondaryText))
            }
        }
    }
}
