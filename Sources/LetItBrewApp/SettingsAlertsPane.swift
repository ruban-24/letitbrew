import LetItBrewAppCore
import SwiftUI

struct AlertsSettingsPane: View {
    @EnvironmentObject private var model: LetItBrewAppModel
    @Binding var showsPhoneSetup: Bool

    var body: some View {
        Group {
            if showsPhoneSetup, model.phoneAlerts.isOn {
                PhoneAlertsSettingsSection(phone: model.phoneAlerts) {
                    showsPhoneSetup = false
                }
            } else {
                overview
            }
        }
        .onAppear {
            model.refreshDesktopAlertAuthorization()
            if !model.phoneAlerts.isOn { showsPhoneSetup = false }
        }
        .onChange(of: model.phoneAlerts.isOn) { _, isOn in
            if !isOn { showsPhoneSetup = false }
        }
    }

    private var overview: some View {
        SettingsPaneScroll {
            AlertNotificationPreview(preview: AlertPolicy.preview(settings: previewSettings))

            SettingsGroup(title: "Tell me when") {
                HStack(spacing: 8) {
                    Toggle("Needs you", isOn: $model.needsYouAlerts)
                        .help("After an agent waits for 30 seconds")
                    Toggle("Finished", isOn: $model.finishedAlerts)
                        .help("Agents and held commands that ran for at least 3 minutes")
                    Toggle("Battery or heat", isOn: $model.stoppedForPowerAlerts)
                        .help("Battery or heat lets your Mac sleep")
                    Toggle("Wi-Fi drops", isOn: $model.wifiDroppedAlerts)
                        .help("Wi-Fi drops while the lid is closed")
                }
                .toggleStyle(SettingsChipToggleStyle())
                .settingsRowPadding()
            }
            .disabled(!model.hasAlertChannel)

            SettingsGroup {
                SettingsToggleRow(
                    systemImage: "bell",
                    title: "Desktop alerts",
                    subtitle: "Show alerts on this Mac.",
                    isOn: Binding(
                        get: { model.desktopAlerts },
                        set: { model.setDesktopAlerts($0) }
                    )
                )

                if model.desktopAlerts, model.desktopAlertAuthorization == .denied {
                    HStack(spacing: 14) {
                        SettingsWarning(text: "Notifications for Snoozy are turned off in System Settings.")
                        Spacer(minLength: 0)
                        Button("Open Settings…") { DesktopAlerts.openNotificationSettings() }
                            .buttonStyle(SnoozyButtonStyle())
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 12)
                }

                SettingsRowDivider()

                PhoneAlertsSummaryRow(phone: model.phoneAlerts) {
                    showsPhoneSetup = true
                }
            }

            SettingsGroup(title: "Privacy") {
                SettingsToggleRow(
                    title: "Hide project names",
                    subtitle: "Show only the agent name in alerts.",
                    isOn: $model.hideProjectNamesInAlerts
                )
            }
            .disabled(!model.hasAlertChannel)

            SettingsHint(systemImage: "checkmark.shield", text: "Alerts never include your prompts or questions.")
        }
    }

    private var previewSettings: AlertSettings {
        AlertSettings(
            desktopAlerts: model.desktopAlerts,
            needsYou: model.needsYouAlerts,
            finished: model.finishedAlerts,
            stoppedForPower: model.stoppedForPowerAlerts,
            wifiDropped: model.wifiDroppedAlerts,
            hideProjectNames: model.hideProjectNamesInAlerts,
            phoneAlerts: model.phoneAlerts.isWorking
        )
    }
}

private struct AlertNotificationPreview: View {
    let preview: AlertPreview

    private static let window = SnoozyColors.dynamic(light: 0xFFFFFF, dark: 0x252932, lightAlpha: 0xEE / 255, darkAlpha: 0xF5 / 255)
    private static let windowRim = SnoozyColors.dynamic(light: 0xFFFFFF, dark: 0xFFFFFF, lightAlpha: 0.6, darkAlpha: 0x21 / 255)
    private static let windowShadow = SnoozyColors.dynamic(light: 0x1D2A56, dark: 0x000000, lightAlpha: 0x21 / 255, darkAlpha: 0x44 / 255)

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 15, style: .continuous)
        HStack(spacing: 10) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 40, height: 40)
            VStack(alignment: .leading, spacing: 1) {
                HStack(alignment: .firstTextBaseline) {
                    Text(preview.title)
                        .settingsType(13, .semibold)
                        .foregroundStyle(SnoozyColors.ink)
                        .minimumScaleFactor(0.85)
                    Spacer(minLength: 6)
                    Text("now")
                        .font(.system(size: 11))
                        .foregroundStyle(SnoozyColors.tertiaryText)
                }
                Text(preview.body)
                    .settingsType(12)
                    .foregroundStyle(SnoozyColors.secondaryText)
            }
            .lineLimit(1)
        }
        .padding(10)
        .padding(.trailing, 4)
        .frame(width: 350)
        .background(shape.fill(Self.window).shadow(color: Self.windowShadow, radius: 7.5, y: 5))
        .overlay(shape.strokeBorder(Self.windowRim, lineWidth: 0.5))
        .frame(maxWidth: .infinity)
        .frame(height: 102)
        .background(SettingsScenery(scene: .alerts))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Alert preview: \(preview.title). \(preview.body)")
    }
}
