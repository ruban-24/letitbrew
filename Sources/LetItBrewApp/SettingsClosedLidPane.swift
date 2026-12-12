import LetItBrewAppCore
import SwiftUI

struct ClosedLidSettingsPane: View {
    @EnvironmentObject private var model: LetItBrewAppModel
    @Binding var presentedRecovery: RecoveryGuidance?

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
                attentionCard(helper, guidance: guidance)
            } else {
                statusCard(helper)
            }

            switches

            if guidance == nil {
                SettingsGroup {
                    SettingsRow(
                        title: "Closed-lid service",
                        subtitle: "The service lets your Mac sleep if Snoozy stops responding."
                    ) {
                        if helper.showsProgress {
                            ProgressView()
                                .controlSize(.small)
                                .accessibilityLabel(helper.status)
                        } else {
                            Button("Repair") { model.refreshBackgroundHelper() }
                                .buttonStyle(SnoozyButtonStyle())
                                .accessibilityHint("Checks the closed-lid service again and restarts it if needed")
                        }
                    }
                    .disabled(!model.keepWorkingWithLidClosed)
                    displaySleepStatus
                        .padding(.horizontal, 16)
                        .padding(.bottom, 12)
                }
            } else {
                displaySleepStatus
                    .padding(.horizontal, 2)
            }
        }
        .onAppear { model.refreshBackgroundHelper() }
    }

    private var card: ClosedLidCard {
        ClosedLidCard(
            closedLidEnabled: model.keepWorkingWithLidClosed,
            recoveryState: model.daemonRecoveryState
        )
    }

    private func statusCard(_ helper: BackgroundHelperPresentation) -> some View {
        ClosedLidCardLayout(scene: .closedLid, height: 144) {
            SnoozyRenderImage(.closedLidScene)
                .saturation(model.keepWorkingWithLidClosed ? 1 : 0.45)
        } copy: {
            ClosedLidCardTitle(card.title)
            HStack(spacing: 7) {
                if helper.showsProgress {
                    ProgressView()
                        .controlSize(.mini)
                        .accessibilityHidden(true)
                } else {
                    SettingsStatusDot(color: model.keepWorkingWithLidClosed && model.daemonRecoveryState == .ready
                        ? SnoozyColors.connected
                        : SettingsStyle.inactive)
                }
                Text(card.status)
                    .settingsType(13, .medium, lineSpacing: 2)
                    .foregroundStyle(SnoozyColors.ink)
            }
            .padding(.top, 6)
            Text(card.explanation)
                .settingsType(12)
                .foregroundStyle(SnoozyColors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 355, alignment: .leading)
                .padding(.top, 8)
        }
        .accessibilityElement(children: .combine)
    }

    private func attentionCard(_ helper: BackgroundHelperPresentation, guidance: RecoveryGuidance) -> some View {
        ClosedLidCardLayout(scene: .closedLidAttention, height: 164) {
            SnoozyRenderImage(.closedLidScene)
                .saturation(0.55)
                .opacity(0.58)
        } copy: {
            ClosedLidCardTitle(card.title)
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                SettingsWarningSymbol()
                Text(card.status)
                    .settingsType(13, .medium, lineSpacing: 2)
                    .foregroundStyle(SettingsStyle.warning)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                    .help(helper.detail)
            }
            .padding(.top, 6)
            Text(card.explanation)
                .settingsType(12)
                .foregroundStyle(SnoozyColors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 4)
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
            .padding(.top, 12)
        }
    }

    private var switches: some View {
        SettingsGroup {
            SettingsToggleRow(
                title: "Keep agents working when the lid is closed",
                subtitle: "The service runs on your Mac. Agent data stays here unless you turn on phone alerts.",
                isOn: Binding(
                    get: { model.keepWorkingWithLidClosed },
                    set: { model.setKeepWorkingWithLidClosed($0) }
                )
            )
            SettingsRowDivider()
            SettingsToggleRow(
                title: "Use Low Power Mode while the lid is closed",
                subtitle: model.keepWorkingWithLidClosed
                    ? "Snoozy turns it on while agents work without an external display. It restores your preference when you open the lid or work ends."
                    : "Available when closed lid is on.",
                isOn: $model.useLowPowerModeWithLidClosed
            )
            .disabled(!model.keepWorkingWithLidClosed)

            if let message = model.lowPowerModeMessage {
                SettingsWarning(text: message)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 12)
            }
        }
    }

    @ViewBuilder
    private var displaySleepStatus: some View {
        if model.lidCloseDisplaySleepInProgress {
            ProgressView("Turning off displays…")
                .controlSize(.small)
                .font(.system(size: 12))
        }
        if let message = model.lidCloseDisplaySleepMessage {
            SettingsWarning(text: message)
        }
    }
}

private struct ClosedLidCardTitle: View {
    let title: String

    init(_ title: String) {
        self.title = title
    }

    var body: some View {
        Text(title)
            .settingsType(19, .semibold)
            .tracking(-0.4)
            .foregroundStyle(SnoozyColors.ink)
            .accessibilityAddTraits(.isHeader)
    }
}

private struct ClosedLidCardLayout<Illustration: View, Copy: View>: View {
    let scene: SettingsScenery.Scene
    let height: CGFloat
    @ViewBuilder let illustration: Illustration
    @ViewBuilder let copy: Copy

    private static var attentionRim: Color { SnoozyColors.dynamic(light: 0xE7C890, dark: 0x685936) }
    private static var illustrationShadow: Color {
        SnoozyColors.dynamic(light: 0x1F2440, dark: 0x1F2440, lightAlpha: 0x1C / 255, darkAlpha: 0x1C / 255)
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 13, style: .continuous)
        let needsAttention = scene == .closedLidAttention
        HStack(spacing: 16) {
            illustration
                .frame(width: 174, height: 116)
                .shadow(color: Self.illustrationShadow, radius: 3, y: 5)
            VStack(alignment: .leading, spacing: 0) {
                copy
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.leading, 10)
        .padding(.trailing, 20)
        .padding(.vertical, 12)
        .frame(minHeight: height)
        .background(SettingsScenery(scene: scene))
        .clipShape(shape)
        .overlay(shape.strokeBorder(
            needsAttention ? Self.attentionRim : SnoozyColors.edge,
            lineWidth: needsAttention ? 0.75 : 0.5
        ))
        .background(shape.fill(SnoozyColors.card).shadow(color: SnoozyColors.cardShadow, radius: 1, y: 1))
    }
}
