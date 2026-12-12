import LetItBrewAppCore
import SwiftUI

struct AboutSettingsPane: View {
    @EnvironmentObject private var model: LetItBrewAppModel
    @Environment(\.openURL) private var openURL
    @Binding var presentedRecovery: RecoveryGuidance?

    var body: some View {
        SettingsPaneScroll {
            AboutSkyCard(look: model.look)

            HStack(spacing: 8) {
                link("GitHub", ProductLinks.repository, hint: "Open the Snoozy repository")
                link("Release notes", ProductLinks.releases, hint: "Open Snoozy releases")
                link("Report an issue", ProductLinks.reportIssue, hint: "Open a new Snoozy issue")
                link("Privacy", ProductLinks.privacy, hint: "Open the Snoozy privacy notice")
            }
            .frame(maxWidth: .infinity)

            uninstallControl
                .frame(maxWidth: .infinity)
                .padding(.top, -8)
        }
    }

    private func link(_ title: String, _ url: URL, hint: String) -> some View {
        Button { openURL(url) } label: {
            HStack(spacing: 5) {
                Text(title)
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(SnoozyColors.secondaryText)
                    .accessibilityHidden(true)
            }
        }
            .buttonStyle(AboutLinkStyle())
            .accessibilityAddTraits(.isLink)
            .accessibilityHint(hint)
            .help(url.absoluteString)
    }

    private var uninstallControl: some View {
        VStack(spacing: 8) {
            Button("Uninstall Snoozy…") { model.beginUninstall() }
                .buttonStyle(.plain)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(SnoozyColors.destructiveText)
                .frame(height: 28)
                .disabled(model.uninstallInProgress || model.updateBlocksOtherActions)
            if case .blocked(let failure, let offersDiagnostic) = model.uninstallState {
                let guidance = OperationRecoveryCatalog.uninstall(
                    step: failure.step,
                    failureInstruction: failure.message,
                    diagnostic: offersDiagnostic
                        ? model.uninstallDiagnostic(for: [failure])
                        : nil
                )
                VStack(spacing: 4) {
                    HStack(spacing: 6) {
                        SettingsWarningSymbol()
                        Text(guidance.title)
                            .settingsType(13, .semibold)
                            .foregroundStyle(SnoozyColors.ink)
                    }
                    Text(guidance.summary)
                        .settingsType(12)
                        .textSelection(.enabled)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(SnoozyColors.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 8) {
                        Button("Try Again") { model.retryUninstall() }
                            .buttonStyle(SnoozyButtonStyle(kind: .primary))
                            .disabled(model.uninstallInProgress || model.updateBlocksOtherActions)
                        Button("Recovery Steps…") {
                            presentedRecovery = guidance
                        }
                        .buttonStyle(SnoozyButtonStyle())
                        if model.isPaused {
                            Button("Resume Snoozy") {
                                model.resumeAfterBlockedUninstall()
                            }
                            .buttonStyle(SnoozyButtonStyle())
                        }
                    }
                    .padding(.top, 8)
                }
                .frame(maxWidth: .infinity)
                .padding(16)
                .frame(maxWidth: 420)
                .settingsCard()
            }
        }
    }
}

private struct AboutLinkStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(SnoozyColors.ink)
            .padding(.horizontal, 13)
            .frame(height: 30)
            .background(Capsule().fill(SnoozyColors.card).shadow(color: SnoozyColors.cardShadow, radius: 1, y: 1))
            .overlay(Capsule().strokeBorder(SnoozyColors.edge, lineWidth: 0.5))
            .opacity(configuration.isPressed ? 0.75 : 1)
            .modifier(SnoozyFocusRing(shape: Capsule()))
            .contentShape(Capsule())
    }
}

private struct AboutSkyCard: View {
    let look: SnoozyLook

    private static let size = CGSize(width: 612, height: 274)
    private static let ink = fixed(0x1B2350)
    private static let versionInk = fixed(0x404C76)
    private static let horizon = fixed(0xFFE7E3)
    private static let glow = fixed(0xFFF9EE, alpha: 0xAD / 255)
    private static let rim = fixed(0x1B2350, alpha: 0x25 / 255)
    private static let avatarShadow = fixed(0x1E2850, alpha: 0x2E / 255)

    private static func fixed(_ hex: UInt32, alpha: CGFloat = 1) -> Color {
        SnoozyColors.dynamic(light: hex, dark: hex, lightAlpha: alpha, darkAlpha: alpha)
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        VStack(spacing: 0) {
            SnoozyRenderImage(.avatar(look))
                .frame(width: 155, height: 155)
                .shadow(color: Self.avatarShadow, radius: 3.5, y: 8)
                .padding(.top, 10)
            Text("Snoozy")
                .settingsType(24, .bold)
                .tracking(-0.55)
                .foregroundStyle(Self.ink)
            Text("Version \(SnoozyVersion.short)")
                .settingsType(12.5, leading: 2)
                .foregroundStyle(Self.versionInk)
                .textSelection(.enabled)
                .padding(.top, 2)
            Text("Keeps your Mac awake while your agents work, then lets it sleep.")
                .settingsType(13, .medium, leading: 2)
                .foregroundStyle(Self.ink)
                .padding(.top, 12)
        }
        .frame(width: Self.size.width, height: Self.size.height, alignment: .top)
        .background(sky)
        .clipShape(shape)
        .overlay(shape.strokeBorder(Self.rim, lineWidth: 0.5))
        .accessibilityElement(children: .combine)
    }

    private var sky: some View {
        ZStack {
            Self.horizon
            skyImage(alignment: .top)
            skyImage(alignment: .bottom)
                .mask(LinearGradient(
                    stops: [.init(color: .clear, location: 0.3), .init(color: .black, location: 0.89)],
                    startPoint: .top,
                    endPoint: .bottom
                ))
            RadialGradient(colors: [Self.glow, Self.glow.opacity(0)], center: .center, startRadius: 0, endRadius: 140)
                .frame(width: 280, height: 280)
                .scaleEffect(x: 1.5)
                .position(x: Self.size.width * 0.5, y: Self.size.height * 0.37)
        }
        .accessibilityHidden(true)
    }

    private func skyImage(alignment: Alignment) -> some View {
        SnoozyRenderImage(.welcomeSky)
            .frame(width: Self.size.width, height: Self.size.width * 933 / 1400)
            .frame(width: Self.size.width, height: Self.size.height, alignment: alignment)
    }
}

struct UninstallConfirmationSheet: View {
    let confirm: () -> Void
    let cancel: () -> Void

    private static let surface = SnoozyColors.dynamic(light: 0xFFFFFF, dark: 0x2A2A2E)
    private static let avatarShadow = SnoozyColors.dynamic(light: 0x1B2350, dark: 0xFFFFFF, lightAlpha: 0x22 / 255, darkAlpha: 0x1A / 255)

    private static let points = [
        "Disconnects agents by removing its hooks",
        "Stops and removes the closed-lid service",
        "Deletes settings and session records",
        "Moves Snoozy to the Trash",
    ]

    var body: some View {
        VStack(spacing: 0) {
            SnoozyRenderImage(.avatar(.nightcap, .asleep))
                .frame(width: 64, height: 64)
                .shadow(color: Self.avatarShadow, radius: 2.5, y: 3)
            Text("Uninstall Snoozy?")
                .settingsType(17, .bold, leading: 2)
                .foregroundStyle(SnoozyColors.ink)
                .padding(.top, 5)
                .padding(.bottom, 10)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 5) {
                ForEach(Self.points, id: \.self) { point in
                    HStack(spacing: 9) {
                        Circle()
                            .fill(SnoozyColors.secondaryText)
                            .frame(width: 4, height: 4)
                            .accessibilityHidden(true)
                        Text(point)
                            .settingsType(12.5, leading: 3)
                            .foregroundStyle(SnoozyColors.secondaryText)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 10) {
                Button("Cancel", action: cancel)
                    .buttonStyle(UninstallSheetButtonStyle(fill: SnoozyColors.neutralButton, ink: SnoozyColors.ink))
                    .keyboardShortcut(.cancelAction)
                Button("Uninstall", action: confirm)
                    .buttonStyle(UninstallSheetButtonStyle(fill: SnoozyColors.destructive, ink: .white))
            }
            .padding(.top, 16)
        }
        .padding(.top, 12)
        .padding([.horizontal, .bottom], 20)
        .frame(width: 330)
        .presentationBackground(Self.surface)
    }
}

private struct UninstallSheetButtonStyle: ButtonStyle {
    let fill: Color
    let ink: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(ink)
            .frame(maxWidth: .infinity)
            .frame(height: 32)
            .background(Capsule().fill(fill))
            .opacity(configuration.isPressed ? 0.75 : 1)
            .modifier(SnoozyFocusRing(shape: Capsule()))
            .contentShape(Capsule())
    }
}
