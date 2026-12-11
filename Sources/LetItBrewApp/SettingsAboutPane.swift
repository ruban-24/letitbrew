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
                .padding(.top, 4)
        }
    }

    private func link(_ title: String, _ url: URL, hint: String) -> some View {
        Button(title) { openURL(url) }
            .buttonStyle(SettingsLinkChipStyle())
            .accessibilityAddTraits(.isLink)
            .accessibilityHint(hint)
            .help(url.absoluteString)
    }

    private var uninstallControl: some View {
        VStack(spacing: 8) {
            Button("Uninstall Snoozy…") { model.beginUninstall() }
                .buttonStyle(.plain)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(SettingsStyle.destructiveText)
                .disabled(model.uninstallInProgress || model.updateBlocksOtherActions)
            if case .blocked(let failure, let offersDiagnostic) = model.uninstallState {
                let guidance = OperationRecoveryCatalog.uninstall(
                    step: failure.step,
                    failureInstruction: failure.message,
                    diagnostic: offersDiagnostic
                        ? model.uninstallDiagnostic(for: [failure])
                        : nil
                )
                VStack(spacing: 6) {
                    Text(guidance.title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(SnoozyColors.ink)
                    Text(guidance.summary)
                        .font(.system(size: 12))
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
                    .padding(.top, 2)
                }
                .frame(maxWidth: 420)
                .padding(14)
                .settingsCard()
            }
        }
    }
}

private struct AboutSkyCard: View {
    let look: SnoozyLook

    private static let skyTop = SnoozyColors.dynamic(light: 0xD9DCF8, dark: 0x141A3D)
    private static let skyMiddle = SnoozyColors.dynamic(light: 0xE9E3F7, dark: 0x1D2150)
    private static let skyBottom = SnoozyColors.dynamic(light: 0xF8E7EF, dark: 0x2A2152)
    private static let star = SnoozyColors.dynamic(light: 0xFFFFFF, dark: 0xF6D36B, lightAlpha: 0.9, darkAlpha: 0.7)
    private static let cloud = SnoozyColors.dynamic(light: 0xFFFFFF, dark: 0xFFFFFF, lightAlpha: 0.55, darkAlpha: 0.06)

    private static let stars: [(x: CGFloat, y: CGFloat, size: CGFloat)] = [
        (0.07, 0.14, 3), (0.2, 0.32, 2), (0.83, 0.1, 4), (0.9, 0.24, 6),
        (0.76, 0.3, 2), (0.94, 0.46, 3), (0.12, 0.6, 2), (0.66, 0.06, 2),
    ]

    var body: some View {
        ZStack(alignment: .top) {
            LinearGradient(
                colors: [Self.skyTop, Self.skyMiddle, Self.skyBottom],
                startPoint: .top,
                endPoint: .bottom
            )
            GeometryReader { proxy in
                ForEach(Array(Self.stars.enumerated()), id: \.offset) { _, star in
                    Image(systemName: star.size > 4 ? "sparkle" : "circle.fill")
                        .font(.system(size: star.size * (star.size > 4 ? 2 : 1)))
                        .foregroundStyle(Self.star)
                        .position(x: proxy.size.width * star.x, y: proxy.size.height * star.y)
                }
                Ellipse()
                    .fill(Self.cloud)
                    .frame(width: 140, height: 46)
                    .position(x: 40, y: proxy.size.height + 6)
            }
            .accessibilityHidden(true)
            VStack(spacing: 0) {
                SnoozyRenderImage(.avatar(look))
                    .frame(width: 150, height: 150)
                    .shadow(color: SnoozyColors.ink.opacity(0.2), radius: 7, y: 10)
                    .padding(.top, 8)
                Text("Snoozy")
                    .font(.system(size: 22, weight: .heavy))
                    .foregroundStyle(SnoozyColors.ink)
                Text("Version \(SnoozyVersion.short)")
                    .font(.system(size: 12.5))
                    .foregroundStyle(SnoozyColors.secondaryText)
                    .textSelection(.enabled)
                Text("Keeps your Mac awake while your agents work, then lets it sleep.")
                    .font(.system(size: 13))
                    .foregroundStyle(SnoozyColors.ink)
                    .multilineTextAlignment(.center)
                    .padding(.top, 6)
                    .padding(.horizontal, 24)
            }
        }
        .frame(height: 250)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(SettingsStyle.cardLine, lineWidth: 0.5)
        )
        .accessibilityElement(children: .combine)
    }
}

struct UninstallConfirmationSheet: View {
    let confirm: () -> Void
    let cancel: () -> Void

    private static let points = [
        "Disconnects your agents (removes Snoozy’s hooks)",
        "Stops and removes the closed-lid service",
        "Deletes settings and session records",
        "Moves Snoozy to the Trash",
    ]

    var body: some View {
        VStack(spacing: 0) {
            SnoozyRenderImage(.avatar(.nightcap, .asleep))
                .frame(width: 96, height: 96)
                .shadow(color: SnoozyColors.ink.opacity(0.25), radius: 6, y: 8)
            Text("Uninstall Snoozy?")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(SnoozyColors.ink)
                .padding(.top, 4)
                .padding(.bottom, 10)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Self.points, id: \.self) { point in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("•")
                            .fontWeight(.bold)
                            .foregroundStyle(SnoozyColors.navy)
                            .accessibilityHidden(true)
                        Text(point)
                            .foregroundStyle(SnoozyColors.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .font(.system(size: 12.5))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 10) {
                Button("Cancel", action: cancel)
                    .buttonStyle(SnoozyButtonStyle(fillsWidth: true))
                    .keyboardShortcut(.cancelAction)
                Button("Uninstall", action: confirm)
                    .buttonStyle(SnoozyButtonStyle(kind: .destructive, fillsWidth: true))
            }
            .padding(.top, 16)
        }
        .padding(20)
        .frame(width: 330)
    }
}
