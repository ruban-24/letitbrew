import Foundation
import LetItBrewAppCore
import SwiftUI

struct CommandLineToolSettingsSection: View {
    var actionsBlocked: Bool
    @State private var state = CommandLineTool.state(at: locations)
    @State private var isWorking = false
    @State private var failureMessage: String?

    private static let locations = CommandLineToolLocations(
        bundledCLI: Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/snoozy").path
    )

    var body: some View {
        let presentation = CommandLineToolPresentation(state: state)
        VStack(alignment: .leading, spacing: 7) {
            SettingsGroup(title: "Command-line tool") {
                HStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(Text("snoozy").font(.system(size: 12, design: .monospaced))) command")
                            .settingsType(13, .medium)
                            .foregroundStyle(SnoozyColors.ink)
                        detail(presentation)
                            .settingsType(12)
                            .foregroundStyle(SnoozyColors.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                    if isWorking {
                        ProgressView()
                            .controlSize(.small)
                    } else if let action = presentation.action {
                        Button(action.title) { perform(action) }
                            .buttonStyle(SnoozyButtonStyle())
                            .disabled(actionsBlocked)
                    }
                }
                .settingsRowPadding()
                .onAppear(perform: refresh)
            }
            if let footer = presentation.footer {
                note(footer)
                    .settingsType(12)
                    .foregroundStyle(SnoozyColors.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 2)
            }
        }
        .alert(
            "Couldn’t change the command-line tool",
            isPresented: Binding(
                get: { failureMessage != nil },
                set: { if !$0 { failureMessage = nil } }
            )
        ) {
            Button("OK") { failureMessage = nil }
        } message: {
            Text(failureMessage ?? "")
        }
    }

    private func detail(_ presentation: CommandLineToolPresentation) -> Text {
        guard presentation.showsInstalledDot else { return Text(presentation.detail) }
        return Text("\(Text("●").foregroundStyle(SnoozyColors.connected)) \(presentation.detail)")
            .accessibilityLabel(presentation.detail)
    }

    private func note(_ markdown: String) -> Text {
        var note = (try? AttributedString(markdown: markdown)) ?? AttributedString(markdown)
        for run in note.runs where run.inlinePresentationIntent == .code {
            note[run.range].font = .system(size: 11.5, design: .monospaced)
        }
        return Text(note)
    }

    private func refresh() {
        state = CommandLineTool.state(at: Self.locations)
    }

    private func perform(_ action: CommandLineToolPresentation.Action) {
        let command = switch action {
        case .install: CommandLineTool.installCommand(at: Self.locations)
        case .remove: CommandLineTool.removeCommand(at: Self.locations)
        }
        guard let command else {
            refresh()
            return
        }
        isWorking = true
        Task {
            let outcome = await Task.detached(priority: .userInitiated) {
                Self.runWithAdministratorPrompt(command)
            }.value
            isWorking = false
            refresh()
            if case .failed(let message) = outcome {
                failureMessage = message
            }
        }
    }

    private nonisolated static func runWithAdministratorPrompt(
        _ command: String
    ) -> CommandLineToolAuthorization {
        let result = BoundedProcessRunner.run(
            executableURL: URL(fileURLWithPath: "/usr/bin/osascript"),
            arguments: ["-e", CommandLineTool.administratorAppleScript(running: command)],
            timeout: 600
        )
        if let launchError = result.launchError { return .failed(launchError) }
        if result.timedOut { return .failed("The password prompt timed out.") }
        return CommandLineToolAuthorization.outcome(
            status: result.status,
            output: String(decoding: result.output, as: UTF8.self)
        )
    }
}
