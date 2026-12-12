import LetItBrewAppCore
import SwiftUI

struct ClosedLidSettingsPane: View {
    @EnvironmentObject private var model: LetItBrewAppModel
    @Binding var presentedRecovery: RecoveryGuidance?

    private static let heroStart = SnoozyColors.dynamic(light: 0xEEF0FF, dark: 0x1F2446)
    private static let heroEnd = SnoozyColors.dynamic(light: 0xFFF8E6, dark: 0x2A2540)
    private static let attentionStart = SnoozyColors.dynamic(light: 0xFFF4E8, dark: 0x3A2716)
    private static let attentionEnd = SnoozyColors.dynamic(light: 0xFFF9EC, dark: 0x33281A)
    private static let attentionLine = SnoozyColors.dynamic(light: 0xF6D1AE, dark: 0x7A4A22)

    var body: some View {
        let helper = BackgroundHelperPresentationPolicy.resolve(
            closedLidEnabled: model.keepWorkingWithLidClosed,
            recoveryState: model.daemonRecoveryState
        )
        let guidance = helper.requiresAttention
            ? OperationRecoveryCatalog.closedLid(state: model.daemonRecoveryState)
            : nil

        return SettingsPaneScroll {
            if let guidance {
                attentionHero(helper, guidance: guidance)
            } else {
                hero(helper)
            }

            switches

            if guidance == nil {
                SettingsGroup {
                    SettingsRow(
                        title: "Closed-lid service",
                        subtitle: "Runs locally and lets go if Snoozy stops talking to it."
                    ) {
                        if helper.showsProgress {
                            ProgressView()
                                .controlSize(.small)
                                .accessibilityLabel(helper.status)
                        } else {
                            Button("Repair") { model.refreshBackgroundHelper() }
                                .buttonStyle(SnoozyButtonStyle())
                                .disabled(!model.keepWorkingWithLidClosed)
                                .accessibilityHint("Checks the closed-lid service again and restarts it if needed")
                        }
                    }
                    displaySleepStatus
                }
            } else {
                displaySleepStatus
                SettingsNote(text: "Until it’s repaired, Snoozy keeps the Mac awake only while the lid is open.")
            }
        }
        .onAppear { model.refreshBackgroundHelper() }
    }

    private func hero(_ helper: BackgroundHelperPresentation) -> some View {
        HStack(spacing: 16) {
            SnoozyRenderImage(.closedLidScene)
                .frame(width: 170, height: 113)
            VStack(alignment: .leading, spacing: 4) {
                Text(model.keepWorkingWithLidClosed ? "Closed lid is on" : "Closed lid is off")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(SnoozyColors.ink)
                HStack(spacing: 6) {
                    if helper.showsProgress {
                        ProgressView()
                            .controlSize(.mini)
                            .accessibilityHidden(true)
                    } else {
                        SettingsStatusDot(color: model.keepWorkingWithLidClosed && model.daemonRecoveryState == .ready
                            ? SettingsStyle.connected
                            : SettingsStyle.muted)
                    }
                    Text(serviceStatus(helper))
                        .font(.system(size: 13))
                        .foregroundStyle(SnoozyColors.ink)
                }
                Text(model.keepWorkingWithLidClosed
                     ? "Close the lid and your agents keep going. The Mac sleeps when they finish."
                     : "Turn it on below to keep agents working when you close the lid.")
                    .font(.system(size: 12))
                    .foregroundStyle(SnoozyColors.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(LinearGradient(colors: [Self.heroStart, Self.heroEnd], startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(SettingsStyle.cardLine, lineWidth: 0.5)
        )
        .accessibilityElement(children: .combine)
    }

    private func serviceStatus(_ helper: BackgroundHelperPresentation) -> String {
        guard model.keepWorkingWithLidClosed else { return "Service not in use" }
        if helper.showsProgress {
            return DaemonRecoveryPresentation(state: model.daemonRecoveryState).headline
        }
        return "Service \(helper.status.lowercased())"
    }

    private func attentionHero(_ helper: BackgroundHelperPresentation, guidance: RecoveryGuidance) -> some View {
        HStack(spacing: 16) {
            SnoozyRenderImage(.closedLidScene)
                .frame(width: 150, height: 100)
                .saturation(0.5)
                .opacity(0.55)
            VStack(alignment: .leading, spacing: 4) {
                Text("Closed lid needs attention")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(SnoozyColors.ink)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    SettingsStatusDot(color: SnoozyColors.orange)
                    Text(guidance.summary)
                        .font(.system(size: 13))
                        .foregroundStyle(SettingsStyle.attentionText)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                        .help(helper.detail)
                }
                HStack(spacing: 8) {
                    ForEach(Array(helper.actions.enumerated()), id: \.offset) { _, action in
                        switch action {
                        case .setUp:
                            Button("Repair") { model.setUpDaemon() }
                                .buttonStyle(SnoozyButtonStyle(kind: .primary))
                        case .retry:
                            Button("Repair") { model.retryDaemonConnection() }
                                .buttonStyle(SnoozyButtonStyle(kind: .primary))
                        case .openBackgroundItems:
                            Button("Open Background Items…") { model.openLoginItemSettings() }
                                .buttonStyle(SnoozyButtonStyle(kind: .primary))
                                .help(LoginItemsWording.current.directions)
                        }
                    }
                    Button("What happened?") { presentedRecovery = guidance }
                        .buttonStyle(SnoozyButtonStyle())
                }
                .padding(.top, 6)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(LinearGradient(colors: [Self.attentionStart, Self.attentionEnd], startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Self.attentionLine, lineWidth: 1)
        )
    }

    private var switches: some View {
        SettingsGroup {
            SettingsToggleRow(
                title: "Keep agents working when the lid is closed",
                subtitle: "Uses the local closed-lid service only when enabled. Agent data stays on this Mac unless you turn on phone alerts.",
                isOn: Binding(
                    get: { model.keepWorkingWithLidClosed },
                    set: { model.setKeepWorkingWithLidClosed($0) }
                )
            )
            SettingsRowDivider()
            SettingsToggleRow(
                title: "Use Low Power Mode while the lid is closed",
                subtitle: "Switches on while agents work with the lid shut and no external display. Restores your setting when the lid opens or the work stops.",
                isOn: $model.useLowPowerModeWithLidClosed
            )
            .disabled(!model.keepWorkingWithLidClosed)

            if let message = model.lowPowerModeMessage {
                Text(message)
                    .font(.system(size: 12))
                    .foregroundStyle(SettingsStyle.attentionText)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                    .padding(.horizontal, 14)
                    .padding(.bottom, 10)
            }
        }
    }

    @ViewBuilder
    private var displaySleepStatus: some View {
        if model.lidCloseDisplaySleepInProgress {
            ProgressView("Turning off displays…")
                .controlSize(.small)
                .font(.system(size: 12))
                .padding(.horizontal, 14)
                .padding(.bottom, 10)
        }
        if let message = model.lidCloseDisplaySleepMessage {
            Text(message)
                .font(.system(size: 12))
                .foregroundStyle(SettingsStyle.destructiveText)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 14)
                .padding(.bottom, 10)
        }
    }
}
