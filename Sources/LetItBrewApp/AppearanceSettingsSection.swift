import LetItBrewAppCore
import SwiftUI

struct AppearanceSettingsSection: View {
    @Binding var selection: SnoozyLook
    @Binding var home: SnoozyHome
    let notchAvailable: Bool

    var body: some View {
        Section("Appearance") {
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Robot")
                    Text("Changes right away. It wakes up while your Mac is kept awake.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }

                SnoozyLookPicker(selection: $selection)
            }

            SnoozyHomePicker(home: $home, notchAvailable: notchAvailable)
        }
    }
}

struct SnoozyLookPicker: View {
    @Binding var selection: SnoozyLook
    var previewSize: CGFloat = 40

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 4)

    var body: some View {
        LazyVGrid(columns: columns, spacing: 8) {
            ForEach(SnoozyLook.allCases, id: \.self) { look in
                tile(look)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Robot")
    }

    private func tile(_ look: SnoozyLook) -> some View {
        let isSelected = look == selection
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        return Button {
            selection = look
        } label: {
            VStack(spacing: 6) {
                SnoozyFace(look: look, mood: .awake, size: previewSize, blinks: true)
                Text(look.displayName)
                    .font(.caption)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(shape.fill(isSelected ? Color.accentColor.opacity(0.12) : Color.clear))
            .overlay(
                shape.strokeBorder(
                    isSelected ? Color.accentColor : Color.secondary.opacity(0.25),
                    lineWidth: isSelected ? 2 : 1
                )
            )
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(look.displayName)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

struct SnoozyHomePicker: View {
    @Binding var home: SnoozyHome
    let notchAvailable: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Picker("Show Snoozy in", selection: $home) {
                ForEach(SnoozyHome.allCases, id: \.self) { home in
                    Text(home.displayName).tag(home)
                }
            }
            .pickerStyle(.segmented)
            .disabled(!notchAvailable && home == .menuBar)
            if !notchAvailable {
                Text("Only on a Mac with a notch, while its built-in screen is on.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
