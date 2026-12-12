import AppKit
import LetItBrewAppCore
import SwiftUI

struct LetItBrewSettingsView: View {
    @EnvironmentObject private var model: LetItBrewAppModel
    @State private var selectedPane: SettingsPane
    @State private var presentedRecovery: RecoveryGuidance?
    @State private var showsPhoneSetup: Bool

    init(initialPane: SettingsPane = .general, showsPhoneSetup: Bool = false) {
        _selectedPane = State(initialValue: initialPane)
        _showsPhoneSetup = State(initialValue: showsPhoneSetup)
    }

    private func showRequestedPane() {
        guard let pane = model.requestedSettingsPane else { return }
        selectedPane = pane
        model.requestedSettingsPane = nil
    }

    var body: some View {
        VStack(spacing: 0) {
            SettingsTabBar(selection: $selectedPane)
            pane(selectedPane)
                .frame(width: SettingsStyle.width, height: paneHeight)
                .accessibilityIdentifier("settings-pane-\(selectedPane.id)")
        }
        .frame(width: SettingsStyle.width)
        .background(SnoozyColors.settingsBackground.ignoresSafeArea())
        .background(SettingsWindowChrome(title: selectedPane.title))
        .modifier(HiddenWindowToolbarBackground())
        .tint(SnoozyColors.navy)
        .onAppear(perform: showRequestedPane)
        .onChange(of: model.requestedSettingsPane) { showRequestedPane() }
        .sheet(isPresented: updateCompletionReportBinding) { updateCompletionReport }
        .sheet(isPresented: uninstallReportBinding) { uninstallReport }
        .sheet(isPresented: uninstallConfirmationBinding) {
            UninstallConfirmationSheet(
                confirm: { model.confirmUninstall() },
                cancel: { model.cancelUninstall() }
            )
        }
        .sheet(item: $presentedRecovery) { guidance in
            recoverySheet(guidance)
        }
        .confirmationDialog(
            updateConfirmationTitle,
            isPresented: updateConfirmationBinding,
            titleVisibility: .visible
        ) {
            Button("Install Update") { model.confirmUpdate() }
            Button("Cancel", role: .cancel) { model.cancelUpdate(from: .settings) }
        } message: {
            Text(updateConfirmationMessage)
        }
    }

    private var paneHeight: CGFloat {
        selectedPane == .alerts && showsPhoneSetup ? SettingsPane.phoneSetupHeight : selectedPane.height
    }

    @ViewBuilder
    private func pane(_ pane: SettingsPane) -> some View {
        switch pane {
        case .general:
            GeneralSettingsPane(presentedRecovery: $presentedRecovery)
        case .agents:
            AgentsSettingsPane()
        case .power:
            PowerSettingsPane()
        case .alerts:
            AlertsSettingsPane(showsPhoneSetup: $showsPhoneSetup)
        case .closedLid:
            ClosedLidSettingsPane(presentedRecovery: $presentedRecovery)
        case .about:
            AboutSettingsPane(presentedRecovery: $presentedRecovery)
        }
    }

    private var uninstallReport: some View {
        VStack(alignment: .leading, spacing: 12) {
            if case .report(let leftovers) = model.uninstallState {
                let bundleWasRemoved = !leftovers.contains {
                    $0.step.retainsBundleWhenReported
                }
                Text(bundleWasRemoved
                     ? (leftovers.count == 1
                        ? "Snoozy was removed, but one step needs attention"
                        : "Snoozy was removed, but some steps need attention")
                     : "Snoozy cleanup needs attention")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(SnoozyColors.ink)
                Text(bundleWasRemoved
                     ? "The app bundle and closed-lid service are removed. This window remains open only to show you how to finish cleanup."
                     : "The closed-lid service is stopped. This window remains open only to show you how to finish cleanup.")
                    .font(.system(size: 13))
                    .foregroundStyle(SnoozyColors.secondaryText)
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(leftovers, id: \.step) { leftover in
                            let guidance = OperationRecoveryCatalog.uninstall(
                                step: leftover.step,
                                failureInstruction: leftover.message,
                                diagnostic: model.uninstallDiagnostic(for: [leftover])
                            )
                            VStack(alignment: .leading, spacing: 5) {
                                Text(guidance.title)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(SnoozyColors.ink)
                                Text(guidance.summary)
                                    .font(.system(size: 12))
                                    .foregroundStyle(SnoozyColors.secondaryText)
                                    .fixedSize(horizontal: false, vertical: true)
                                Button("Recovery Steps…") {
                                    presentedRecovery = guidance
                                }
                                .buttonStyle(SnoozyButtonStyle())
                                .padding(.top, 2)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .settingsCard()
                        }
                    }
                }

                HStack(spacing: 12) {
                    Spacer()
                    Button("Finish & Quit") { model.acknowledgeUninstallReport() }
                        .buttonStyle(SnoozyButtonStyle(kind: .primary))
                        .keyboardShortcut(.defaultAction)
                }
            }
        }
        .padding(24)
        .frame(width: 520)
        .interactiveDismissDisabled()
        .onAppear { model.uninstallReportDidAppear() }
        .onDisappear { model.uninstallReportDidDisappear() }
    }

    @ViewBuilder
    private var updateCompletionReport: some View {
        if let report = model.updateCompletionReport {
            VStack(alignment: .leading, spacing: 12) {
                if report.outcome == .success {
                    Text("Snoozy was updated")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(SnoozyColors.ink)
                    Text(report.message)
                        .font(.system(size: 13))
                        .foregroundStyle(SnoozyColors.secondaryText)
                    Text(versionDescription)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(SnoozyColors.ink)
                } else {
                    let guidance = OperationRecoveryCatalog.update(
                        kind: .relaunch,
                        diagnostic: report.diagnostic
                    )
                    Text(guidance.title)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(SnoozyColors.ink)
                    Text(report.message)
                        .font(.system(size: 13))
                        .foregroundStyle(SnoozyColors.secondaryText)
                    Text(guidance.summary)
                        .font(.system(size: 13))
                        .foregroundStyle(SnoozyColors.secondaryText)
                    Button("Recovery Steps…") {
                        presentedRecovery = guidance
                    }
                    .buttonStyle(SnoozyButtonStyle())
                }
                HStack(spacing: 12) {
                    if report.logFile != nil {
                        Button("Reveal Log") { model.revealUpdateLog(report) }
                            .buttonStyle(SnoozyButtonStyle())
                    }
                    Spacer()
                    Button("Done") { model.dismissUpdateCompletionReport() }
                        .buttonStyle(SnoozyButtonStyle(kind: .primary))
                        .keyboardShortcut(.defaultAction)
                }
            }
            .padding(24)
            .frame(width: 460)
        }
    }

    private var updateConfirmationTitle: String {
        guard case .available(let release) = model.updateState else {
            return "Install Snoozy update?"
        }
        return "Install Snoozy \(release.version)?"
    }

    private var updateConfirmationMessage: String {
        "Snoozy will download and verify the signed update, briefly quit, safely transition its closed-lid service if present, and relaunch. Your settings and session records stay in place."
    }

    private var updateConfirmationBinding: Binding<Bool> {
        Binding(
            get: {
                guard model.updateConfirmationSurface == .settings,
                      case .available = model.updateState
                else { return false }
                return true
            },
            set: { presented in
                if !presented && !model.updateInProgress {
                    model.cancelUpdate(from: .settings)
                }
            }
        )
    }

    private var updateCompletionReportBinding: Binding<Bool> {
        Binding(
            get: { model.updateCompletionReport != nil },
            set: { presented in
                if !presented {
                    model.dismissUpdateCompletionReport()
                }
            }
        )
    }

    private var uninstallConfirmationBinding: Binding<Bool> {
        Binding(
            get: {
                UninstallConfirmationPresentationPolicy.isPresented(
                    state: model.uninstallState,
                    inProgress: model.uninstallInProgress
                )
            },
            set: { presented in
                if UninstallConfirmationPresentationPolicy.shouldCancel(
                    presented: presented,
                    state: model.uninstallState,
                    inProgress: model.uninstallInProgress
                ) {
                    model.cancelUninstall()
                }
            }
        )
    }

    private var uninstallReportBinding: Binding<Bool> {
        Binding(
            get: { if case .report = model.uninstallState { true } else { false } },
            set: { _ in }
        )
    }

    private func recoverySheet(_ guidance: RecoveryGuidance) -> some View {
        RecoveryGuidanceSheet(
            guidance: guidance,
            perform: performRecoveryAction,
            dismiss: { presentedRecovery = nil }
        )
    }

    private func performRecoveryAction(_ action: RecoveryAction) {
        switch action {
        case .openURL(let url):
            NSWorkspace.shared.open(url)
        case .copyDetails(let details):
            copyToPasteboard(details)
        case .openLoginItems:
            model.openLoginItemSettings()
        case .revealApplication:
            NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
        }
    }

    private func copyToPasteboard(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    private var versionDescription: String {
        "Version \(SnoozyVersion.short)"
    }
}

enum SnoozyVersion {
    static var short: String {
        Bundle.main.object(
            forInfoDictionaryKey: "CFBundleShortVersionString"
        ) as? String ?? "Development"
    }
}

private struct RecoveryGuidanceSheet: View {
    let guidance: RecoveryGuidance
    let perform: (RecoveryAction) -> Void
    let dismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(guidance.title)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(SnoozyColors.ink)
                .accessibilityAddTraits(.isHeader)

            Text(guidance.summary)
                .font(.system(size: 13))
                .foregroundStyle(SnoozyColors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(guidance.steps.enumerated()), id: \.offset) { index, step in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text("\(index + 1)")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(SnoozyColors.buttonInk)
                            .frame(width: 20, height: 20)
                            .background(Circle().fill(SnoozyColors.button))
                            .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 4 }
                        Text(step.text)
                            .font(.system(size: 13))
                            .foregroundStyle(SnoozyColors.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .settingsCard()

            HStack(spacing: 8) {
                ForEach(Array(guidance.actions.enumerated()), id: \.offset) { _, action in
                    Button(actionLabel(action)) { perform(action) }
                        .buttonStyle(SnoozyButtonStyle())
                        .help(action == .openLoginItems ? loginItemsHelp : "")
                }

                Spacer()

                Button("Done", action: dismiss)
                    .buttonStyle(SnoozyButtonStyle(kind: .primary))
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 480)
    }

    private var loginItemsHelp: String {
        let wording = LoginItemsWording.current
        return guidance.id == "uninstall-login-item" ? wording.openAtLoginHint : wording.directions
    }

    private func actionLabel(_ action: RecoveryAction) -> String {
        switch action {
        case .openURL(let url):
            url == ProductLinks.releases ? "Open Releases" : "Open Link"
        case .copyDetails:
            "Copy Details"
        case .openLoginItems:
            "Open Background Items…"
        case .revealApplication:
            "Reveal in Finder"
        }
    }
}

enum SettingsPane: String, CaseIterable, Identifiable {
    case general = "General"
    case agents = "Agents"
    case power = "Power"
    case alerts = "Alerts"
    case closedLid = "Closed Lid"
    case about = "About"

    var id: String { rawValue.lowercased() }
    var title: String { rawValue }

    var systemImage: String {
        switch self {
        case .general: "gearshape"
        case .agents: "terminal"
        case .power: "bolt"
        case .alerts: "bell"
        case .closedLid: "laptopcomputer"
        case .about: "info.circle"
        }
    }

    var height: CGFloat {
        switch self {
        case .general: 612
        case .agents: 384
        case .power: 384
        case .alerts: 480
        case .closedLid: 394
        case .about: 354
        }
    }

    static let phoneSetupHeight: CGFloat = 610
}
