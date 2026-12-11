import AppKit
import LetItBrewAppCore
import SwiftUI

struct PhoneAlertsSummaryRow: View {
    @ObservedObject var phone: PhoneAlerts
    let openSetup: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            if phone.isOn {
                Button(action: openSetup) { label }
                    .buttonStyle(.plain)
                    .accessibilityHint("Shows the phone alert setup")
            } else {
                label
            }

            Spacer(minLength: 8)

            if phone.isWorking {
                Button(phone.sendTestTitle) { phone.sendTest() }
                    .buttonStyle(SnoozyButtonStyle())
                    .disabled(phone.testState == .sending)
            } else if phone.isOn {
                Button("Continue Setup…", action: openSetup)
                    .buttonStyle(SnoozyButtonStyle(kind: .primary))
            } else if phone.configuration == nil {
                Button("Set Up…") {
                    phone.setUp()
                    openSetup()
                }
                .buttonStyle(SnoozyButtonStyle())
            }

            if phone.configuration != nil {
                Toggle("Phone alerts", isOn: Binding(
                    get: { phone.isOn },
                    set: { on in
                        if on {
                            phone.setUp()
                            if !phone.isWorking { openSetup() }
                        } else if phone.isWorking {
                            phone.turnOff()
                        } else {
                            phone.cancel()
                        }
                    }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }

    private var label: some View {
        HStack(spacing: 12) {
            Image(systemName: "iphone")
                .font(.system(size: 22, weight: .light))
                .foregroundStyle(SnoozyColors.ink)
                .frame(width: 22)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text("Phone alerts")
                        .font(.system(size: 13, weight: .semibold))
                    if phone.isOn {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .semibold))
                            .accessibilityHidden(true)
                    }
                }
                .foregroundStyle(SnoozyColors.ink)
                status
                    .font(.system(size: 12))
                    .foregroundStyle(SnoozyColors.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .contentShape(Rectangle())
    }

    private var status: Text {
        if phone.testState == .failed, let configuration = phone.configuration {
            return Text(phone.testFailureMessage(configuration))
        }
        if phone.isWorking {
            return Text("On · through ntfy · last test sent \(phone.testSentTime)")
        }
        if phone.isOn {
            return Text("Setting up · waiting for a test to arrive")
        }
        if phone.configuration != nil {
            return Text("Off · through ntfy")
        }
        return Text("Get alerts on your phone through the free ntfy app.")
    }
}

struct PhoneAlertsSettingsSection: View {
    @ObservedObject var phone: PhoneAlerts
    let done: () -> Void
    @State private var serverText = ""
    @State private var tokenText = ""
    @FocusState private var focusedField: Field?

    private enum Field {
        case server
        case token
    }

    var body: some View {
        SettingsPaneScroll {
            Button(action: done) {
                Label("Alerts", systemImage: "chevron.left")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(SettingsStyle.ghostInk)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Back to Alerts")

            if let configuration = phone.configuration {
                SettingsGroup(title: phone.isWorking ? "Phone alerts" : "Set up phone alerts") {
                    step(1, title: "Get the free ntfy app") {
                        SettingsNote(text: "App Store or Google Play.")
                    }
                    SettingsRowDivider()
                    step(2, title: "In ntfy, tap + and enter this topic") {
                        topicField(configuration)
                        SettingsNote(text: serverNote(configuration))
                        HStack(spacing: 12) {
                            qrCode(configuration, size: 78)
                            SettingsNote(text: "On Android, scan to open the topic in ntfy.")
                        }
                        .padding(.top, 2)
                    }
                    SettingsRowDivider()
                    step(3, title: "Send a test") {
                        HStack(spacing: 10) {
                            sendTestButton
                            testStatus(configuration)
                        }
                    }
                }

                if phone.isWorking {
                    SettingsGroup {
                        SettingsToggleRow(
                            title: "Always send to phone",
                            subtitle: "Otherwise only when the lid is closed, the screen is locked, or you've been away for 5 minutes.",
                            isOn: $phone.alwaysSendToPhone
                        )
                    }
                }

                SettingsGroup(title: "Advanced") {
                    SettingsRow(title: "Server") {
                        TextField("Server", text: $serverText, prompt: Text(NtfyServer.default.absoluteString))
                            .labelsHidden()
                            .textFieldStyle(.plain)
                            .multilineTextAlignment(.trailing)
                            .font(.system(size: 12.5))
                            .foregroundStyle(SnoozyColors.secondaryText)
                            .focused($focusedField, equals: .server)
                            .onSubmit(commitServer)
                            .frame(maxWidth: 260)
                    }
                    SettingsRowDivider()
                    SettingsRow(title: "Access token", subtitle: "Only for your own server. Kept in your Keychain.") {
                        SecureField("Access token", text: $tokenText, prompt: Text("Optional"))
                            .labelsHidden()
                            .textFieldStyle(.plain)
                            .multilineTextAlignment(.trailing)
                            .font(.system(size: 12.5))
                            .focused($focusedField, equals: .token)
                            .onSubmit(commitToken)
                            .frame(maxWidth: 200)
                    }
                }

                HStack(alignment: .center, spacing: 12) {
                    SettingsNote(text: "Phone alerts go out only when you’re away from your Mac, unless you choose Always send to phone.")
                    if phone.isWorking {
                        Button("Turn Off") { phone.turnOff() }
                            .buttonStyle(SnoozyButtonStyle())
                    } else {
                        Button(phone.hasSentTest ? "Turn Off" : "Cancel") { phone.cancel() }
                            .buttonStyle(SnoozyButtonStyle())
                    }
                }
            }
        }
        .onAppear(perform: loadFields)
        .onChange(of: phone.topic) { loadFields() }
        .onChange(of: phone.token) { tokenText = phone.token ?? "" }
        .onChange(of: focusedField) { previous, _ in
            if previous == .server { commitServer() }
            if previous == .token { commitToken() }
        }
    }

    private func step<Content: View>(
        _ number: Int,
        title: String,
        @ViewBuilder _ content: () -> Content
    ) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(number)")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(SnoozyColors.buttonInk)
                .frame(width: 24, height: 24)
                .background(Circle().fill(SnoozyColors.button))
                .accessibilityLabel("Step \(number)")
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(SnoozyColors.ink)
                    .padding(.top, 3)
                content()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .accessibilityElement(children: .contain)
    }

    private func topicField(_ configuration: NtfyConfiguration) -> some View {
        HStack(spacing: 8) {
            Text(configuration.topic)
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(SnoozyColors.ink)
                .textSelection(.enabled)
                .lineLimit(1)
                .padding(.horizontal, 10)
                .frame(maxWidth: .infinity, minHeight: 30, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(SettingsStyle.field)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(SettingsStyle.cardLine, lineWidth: 0.5)
                        )
                )
                .accessibilityLabel("Topic \(configuration.topic)")
            Button("Copy") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(configuration.topic, forType: .string)
            }
            .buttonStyle(SnoozyButtonStyle())
            .accessibilityHint("Copies the topic")
        }
    }

    private func serverNote(_ configuration: NtfyConfiguration) -> String {
        let warning = "Anyone with this topic can read your alerts, so keep it to yourself."
        guard configuration.server == NtfyServer.default else {
            return "Choose \(NtfyServer.displayHost(configuration.server)) as the server in ntfy. \(warning)"
        }
        return "Leave the server as ntfy.sh. \(warning)"
    }

    @ViewBuilder
    private func testStatus(_ configuration: NtfyConfiguration) -> some View {
        HStack(spacing: 6) {
            switch phone.testState {
            case .sending:
                ProgressView()
                    .controlSize(.mini)
                    .accessibilityHidden(true)
                Text("Sending the test…")
            case .failed:
                SettingsStatusDot(color: SnoozyColors.orange)
                Text(phone.testFailureMessage(configuration))
            case .idle:
                if phone.isWorking {
                    SettingsStatusDot(color: SettingsStyle.connected)
                    Text("Working · test sent at \(phone.testSentTime)")
                } else {
                    SettingsStatusDot(color: SettingsStyle.waiting)
                    Text("Waiting for the test to arrive…")
                }
            }
        }
        .font(.system(size: 12.5))
        .foregroundStyle(SnoozyColors.secondaryText)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var sendTestButton: some View {
        Button(phone.sendTestTitle) {
            commitServer()
            commitToken()
            phone.sendTest()
        }
        .buttonStyle(SnoozyButtonStyle(kind: .primary))
        .disabled(phone.testState == .sending)
    }

    private func qrCode(_ configuration: NtfyConfiguration, size: CGFloat) -> some View {
        Group {
            if let image = NtfyQRCode.image(for: configuration.androidSubscribeLink) {
                Image(nsImage: image)
                    .interpolation(.none)
                    .resizable()
                    .padding(6)
                    .background(.white, in: RoundedRectangle(cornerRadius: 8))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .strokeBorder(SettingsStyle.cardLine, lineWidth: 0.5)
                    )
            } else {
                RoundedRectangle(cornerRadius: 8).fill(.quaternary)
            }
        }
        .frame(width: size, height: size)
        .accessibilityLabel("QR code that opens your topic in ntfy on Android")
    }

    private func loadFields() {
        serverText = phone.server.absoluteString
        tokenText = phone.token ?? ""
    }

    private func commitServer() {
        if !phone.setServer(serverText) {
            serverText = phone.server.absoluteString
        }
    }

    private func commitToken() {
        phone.setToken(tokenText)
    }
}

private extension PhoneAlerts {
    var sendTestTitle: String {
        testState == .sending ? "Sending…" : "Send test"
    }

    var testSentTime: String {
        (testSentAt ?? Date()).formatted(date: .omitted, time: .shortened)
    }

    func testFailureMessage(_ configuration: NtfyConfiguration) -> String {
        "The test didn't reach \(NtfyServer.displayHost(configuration.server)). Check your connection and try again."
    }
}
