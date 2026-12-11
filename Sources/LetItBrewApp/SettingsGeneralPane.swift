import LetItBrewAppCore
import SwiftUI

struct SettingsPaneScroll<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                content
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 18)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}

struct GeneralSettingsPane: View {
    @EnvironmentObject private var model: LetItBrewAppModel
    @Binding var presentedRecovery: RecoveryGuidance?

    var body: some View {
        SettingsPaneScroll {
            AppearanceSettingsSection(
                selection: $model.look,
                home: $model.snoozyHome,
                notchAvailable: model.notchAvailable
            )

            SettingsGroup(title: "Startup") {
                LaunchAtLoginSettingsSection(
                    isOn: Binding(
                        get: { model.launchAtLogin },
                        set: { model.setLaunchAtLogin($0) }
                    ),
                    isUpdating: model.loginItemUpdateInProgress,
                    actionsBlocked: model.updateBlocksOtherActions,
                    errorMessage: model.loginItemMessage,
                    openLoginItems: { model.openLoginItemSettings() }
                )
                .font(.system(size: 13))
                .foregroundStyle(SnoozyColors.ink)
                .settingsRowPadding()
            }

            CommandLineToolSettingsSection(
                actionsBlocked: model.updateBlocksOtherActions || model.uninstallInProgress
            )

            updates
        }
    }

    private var updates: some View {
        SettingsGroup(title: "Updates") {
            SettingsRow(title: updateTitle, subtitle: updateStatus) {
                updateAccessory
            }

            if case .failed(let failure, _) = model.updateState {
                let guidance = OperationRecoveryCatalog.update(
                    kind: failure.kind,
                    diagnostic: model.updateDiagnostic(for: failure)
                )
                SettingsRowDivider()
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(SnoozyColors.orange)
                            .accessibilityHidden(true)
                        Text(guidance.title)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(SnoozyColors.ink)
                    }
                    Text(guidance.summary)
                        .font(.system(size: 12))
                        .foregroundStyle(SnoozyColors.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 8) {
                        Spacer()
                        Button("Dismiss") { model.dismissUpdateStatus() }
                            .buttonStyle(SnoozyButtonStyle())
                        Button("Recovery Steps…") { presentedRecovery = guidance }
                            .buttonStyle(SnoozyButtonStyle())
                        Button("Try Again") { model.retryUpdate() }
                            .buttonStyle(SnoozyButtonStyle(kind: .primary))
                            .disabled(model.updateInProgress)
                    }
                    .padding(.top, 4)
                }
                .settingsRowPadding()
            }
        }
    }

    @ViewBuilder
    private var updateAccessory: some View {
        switch model.updateState {
        case .idle, .failed:
            checkForUpdatesButton("Check for Updates…")
        case .upToDate:
            checkForUpdatesButton("Check Again")
        case .checking, .installing, .readyToQuit:
            ProgressView()
                .controlSize(.small)
        case .available:
            EmptyView()
        }
    }

    private func checkForUpdatesButton(_ title: String) -> some View {
        Button(title) { model.checkForUpdates() }
            .buttonStyle(SnoozyButtonStyle())
            .disabled(model.updateBlocksOtherActions || model.uninstallInProgress)
    }

    private var updateTitle: String {
        let name = "Snoozy \(SnoozyVersion.short)"
        return switch model.updateState {
        case .idle: name
        case .checking: "\(name) · checking…"
        case .upToDate: "\(name) · up to date"
        case .available(let release): "\(name) · \(release.version.description) available"
        case .installing: "\(name) · updating"
        case .readyToQuit: "\(name) · restarting"
        case .failed: "\(name) · check didn’t finish"
        }
    }

    private var updateStatus: String {
        switch model.updateState {
        case .idle, .upToDate: "Checks daily. Nothing installs until you choose."
        case .checking: "Checking for updates…"
        case .available(let release): "Version \(release.version.description) is available."
        case .installing: "Downloading and verifying update…"
        case .readyToQuit: "Update ready. Restarting Snoozy…"
        case .failed: "The last update check didn’t finish."
        }
    }
}
