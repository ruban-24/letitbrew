import SwiftUI

struct PowerSettingsPane: View {
    @EnvironmentObject private var model: LetItBrewAppModel

    var body: some View {
        SettingsPaneScroll {
            SettingsGroup(title: "Battery") {
                SettingsToggleRow(
                    title: "Only keep Mac awake while connected to power",
                    isOn: $model.onlyWhileConnectedToPower
                )
                SettingsRowDivider()
                batteryFloor
                SettingsRowDivider()
                SettingsToggleRow(
                    title: "Respect Low Power Mode",
                    subtitle: "Lets the Mac sleep when you turn on Low Power Mode. Snoozy’s own closed-lid switch doesn’t count.",
                    isOn: $model.respectLowPowerMode
                )
            }

            SettingsGroup(title: "Display") {
                SettingsToggleRow(
                    title: "Let displays sleep while agents work",
                    subtitle: model.allowDisplaysToSleep
                        ? "The system stays awake; only the screen turns off."
                        : "Display idle sleep is held only while an agent keeps the Mac awake.",
                    isOn: $model.allowDisplaysToSleep
                )
            }

            SettingsNote(text: "Snoozy always lets go under serious or critical heat.")
        }
    }

    private var batteryFloor: some View {
        let percent = Int(model.batteryFloor)
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Stop keeping the Mac awake below")
                    .font(.system(size: 13))
                    .foregroundStyle(SnoozyColors.ink)
                Spacer()
                Text("\(percent)%")
                    .font(.system(size: 13, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(SnoozyColors.accent)
            }
            .accessibilityHidden(true)
            Slider(value: $model.batteryFloor, in: 5...50, step: 5) {
                Text("Stop keeping the Mac awake below")
            } minimumValueLabel: {
                EmptyView()
            } maximumValueLabel: {
                EmptyView()
            }
            .labelsHidden()
            .accessibilityLabel("Stop keeping the Mac awake below")
            .accessibilityValue("\(percent)%")
            HStack {
                Text("5%")
                Spacer()
                Text("50%")
            }
            .font(.system(size: 11))
            .foregroundStyle(SnoozyColors.secondaryText)
            .accessibilityHidden(true)
        }
        .padding(.horizontal, 14)
        .padding(.top, 12)
        .padding(.bottom, 10)
        .disabled(model.onlyWhileConnectedToPower)
        .opacity(model.onlyWhileConnectedToPower ? 0.5 : 1)
    }
}
