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
            AlertNotificationPreview(
                alert: AlertPolicy.preview(settings: previewSettings),
                look: model.look
            )
            .opacity(model.hasAlertChannel ? 1 : 0.55)

            VStack(alignment: .leading, spacing: 6) {
                SettingsGroup(title: "Tell me when") {
                    HStack(spacing: 8) {
                        Toggle("Needs you", isOn: $model.needsYouAlerts)
                            .help("After an agent has waited 30 seconds")
                        Toggle("Finished", isOn: $model.finishedAlerts)
                            .help("Agents and held commands that ran 3 minutes or more")
                        Toggle("Battery or heat", isOn: $model.stoppedForPowerAlerts)
                            .help("Keeping awake stops for battery or heat")
                        Toggle("Wi-Fi drops", isOn: $model.wifiDroppedAlerts)
                            .help("Wi-Fi drops while the lid is closed")
                    }
                    .toggleStyle(SettingsChipToggleStyle())
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                }
                .disabled(!model.hasAlertChannel)

                if !model.hasAlertChannel {
                    SettingsNote(text: "Turn on desktop or phone alerts to choose what you hear about.")
                        .padding(.horizontal, 2)
                }
            }

            SettingsGroup {
                SettingsToggleRow(
                    title: "Desktop alerts",
                    subtitle: "Shown on this Mac.",
                    isOn: Binding(
                        get: { model.desktopAlerts },
                        set: { model.setDesktopAlerts($0) }
                    )
                )

                if model.desktopAlerts, model.desktopAlertAuthorization == .denied {
                    HStack(alignment: .center, spacing: 10) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(SnoozyColors.orange)
                            .accessibilityHidden(true)
                        Text("Notifications for Snoozy are turned off in System Settings.")
                            .font(.system(size: 12))
                            .foregroundStyle(SnoozyColors.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 8)
                        Button("Open Settings…") { DesktopAlerts.openNotificationSettings() }
                            .buttonStyle(SnoozyButtonStyle())
                    }
                    .padding(.horizontal, 14)
                    .padding(.bottom, 10)
                }

                SettingsRowDivider()

                PhoneAlertsSummaryRow(phone: model.phoneAlerts) {
                    showsPhoneSetup = true
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                SettingsGroup(title: "Privacy") {
                    SettingsToggleRow(
                        title: "Hide project names",
                        subtitle: "Alerts name only the agent, not the project folder.",
                        isOn: $model.hideProjectNamesInAlerts
                    )
                }
                SettingsNote(text: "Alerts never include your prompts or questions.")
                    .padding(.horizontal, 2)
            }
            .disabled(!model.hasAlertChannel)
        }
    }

    private var previewSettings: AlertSettings {
        AlertSettings(
            desktopAlerts: model.desktopAlerts,
            needsYou: model.needsYouAlerts,
            finished: model.finishedAlerts,
            stoppedForPower: model.stoppedForPowerAlerts,
            wifiDropped: model.wifiDroppedAlerts,
            hideProjectNames: model.hideProjectNamesInAlerts
        )
    }
}

private struct AlertNotificationPreview: View {
    let alert: LetItBrewAppCore.Alert?
    let look: SnoozyLook

    private static let backdropStart = SnoozyColors.dynamic(light: 0xDCE6F8, dark: 0x1D2547)
    private static let backdropEnd = SnoozyColors.dynamic(light: 0xEFE6F7, dark: 0x2A2350)
    private static let bubble = SnoozyColors.dynamic(light: 0xFFFFFF, dark: 0x2C2F48, lightAlpha: 0.9, darkAlpha: 0.95)
    private static let avatarFill = SnoozyColors.dynamic(light: 0xEEF0FF, dark: 0xFFFFFF, darkAlpha: 0.1)

    var body: some View {
        HStack(spacing: 10) {
            SnoozyRenderImage(.avatar(look, alert?.kind == .needsYou ? .needsYou : .awake))
                .frame(width: 34, height: 34)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Self.avatarFill))
            VStack(alignment: .leading, spacing: 1) {
                HStack(alignment: .firstTextBaseline) {
                    Text(alert?.title ?? "No alerts chosen")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundStyle(SnoozyColors.ink)
                        .lineLimit(1)
                    Spacer(minLength: 6)
                    Text("now")
                        .font(.system(size: 11))
                        .foregroundStyle(SnoozyColors.secondaryText)
                }
                Text(alert?.body ?? "Pick what to hear about below.")
                    .font(.system(size: 12))
                    .foregroundStyle(SnoozyColors.secondaryText)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(width: 340)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Self.bubble)
                .shadow(color: SnoozyColors.ink.opacity(0.15), radius: 7, y: 4)
        )
        .frame(maxWidth: .infinity)
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(LinearGradient(
                    colors: [Self.backdropStart, Self.backdropEnd],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ))
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel(alert.map { "Alert preview: \($0.title). \($0.body)" } ?? "No alerts chosen")
    }
}
