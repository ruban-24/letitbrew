import AppKit
import LetItBrewAppCore
import SwiftUI

struct PhoneAlertsSummaryRow: View {
    @ObservedObject var phone: PhoneAlerts
    let openSetup: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            if phone.isOn {
                Button(action: openSetup) { label }
                    .buttonStyle(.plain)
                    .accessibilityHint("Shows the phone alert setup")
            } else {
                label
            }

            Spacer(minLength: 0)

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
                .toggleStyle(SnoozySwitchStyle())
            }
        }
        .settingsRowPadding()
    }

    private var label: some View {
        HStack(spacing: 14) {
            SettingsRowIcon(systemImage: "iphone")
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text("Phone alerts")
                        .settingsType(13, .medium)
                    if phone.isOn {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .semibold))
                            .accessibilityHidden(true)
                    }
                }
                .foregroundStyle(SnoozyColors.ink)
                status
                    .settingsType(12)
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
        return Text("Get alerts through the free ntfy app.")
    }
}

struct PhoneAlertsSettingsSection: View {
    @ObservedObject var phone: PhoneAlerts
    let done: () -> Void
    @State private var serverText = ""
    @State private var tokenText = ""
    @State private var isTopicRevealed = false
    @State private var didCopyTopic = false
    @FocusState private var focusedField: Field?

    private enum Field {
        case server
        case token
    }

    var body: some View {
        SettingsPaneScroll(topInset: 12) {
            VStack(alignment: .leading, spacing: 6) {
                backButton
                if let configuration = phone.configuration {
                    setupSteps(configuration)
                }
            }

            if phone.configuration != nil {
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
                            .focused($focusedField, equals: .server)
                            .onSubmit(commitServer)
                            .modifier(AdvancedFieldStyle())
                    }
                    SettingsRowDivider()
                    SettingsRow(title: "Access token", subtitle: "Only for your own server. Snoozy stores it in Keychain.") {
                        SecureField("Access token", text: $tokenText, prompt: Text(verbatim: ""))
                            .focused($focusedField, equals: .token)
                            .onSubmit(commitToken)
                            .modifier(AdvancedFieldStyle())
                            .accessibilityHint("Optional")
                            .overlay(alignment: .trailing) {
                                if tokenText.isEmpty {
                                    Text("Optional")
                                        .font(.system(size: 12.5))
                                        .foregroundStyle(SnoozyColors.secondaryText)
                                        .allowsHitTesting(false)
                                        .accessibilityHidden(true)
                                }
                            }
                    }
                }

                HStack(spacing: 24) {
                    SettingsNote(text: "Phone alerts go out only when you are away from your Mac, unless you choose Always send to phone.")
                    if phone.isWorking {
                        Button("Turn Off") { phone.turnOff() }
                            .buttonStyle(SnoozyButtonStyle())
                    } else {
                        Button(phone.hasSentTest ? "Turn Off" : "Cancel") { phone.cancel() }
                            .buttonStyle(SnoozyButtonStyle())
                    }
                }
                .padding(.top, -6)
            }
        }
        .defaultFocus($focusedField, nil)
        .onAppear(perform: loadFields)
        .onDisappear { isTopicRevealed = false }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.willCloseNotification)) { _ in
            isTopicRevealed = false
        }
        .onChange(of: phone.topic) {
            isTopicRevealed = false
            loadFields()
        }
        .onChange(of: phone.token) { tokenText = phone.token ?? "" }
        .onChange(of: focusedField) { previous, _ in
            if previous == .server { commitServer() }
            if previous == .token { commitToken() }
        }
        .task(id: didCopyTopic) {
            guard didCopyTopic else { return }
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled { didCopyTopic = false }
        }
    }

    private var backButton: some View {
        Button(action: done) {
            HStack(spacing: 3) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 12, weight: .semibold))
                    .frame(width: 14)
                Text("Alerts")
                    .font(.system(size: 13, weight: .semibold))
            }
            .foregroundStyle(SnoozyColors.ink)
            .frame(height: 28)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Back to Alerts")
    }

    private func setupSteps(_ configuration: NtfyConfiguration) -> some View {
        SettingsGroup(title: phone.isWorking ? "Phone alerts" : "Set up phone alerts") {
            step(1, title: "Get the free ntfy app") {
                SettingsNote(text: "Download it from the App Store or Google Play.")
                    .padding(.top, 3)
            }
            SettingsRowDivider()
            step(2, title: "In ntfy, tap + and enter this topic") {
                topic(configuration)
            }
            SettingsRowDivider()
            step(3, title: "Send a test") {
                HStack(spacing: 10) {
                    sendTestButton
                    testStatus(configuration)
                }
                .padding(.top, 7)
            }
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
                .frame(width: 22, height: 22)
                .background(Circle().fill(SnoozyColors.button))
                .accessibilityLabel("Step \(number)")
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(SnoozyColors.ink)
                    .frame(height: 22)
                content()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .settingsRowPadding()
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private func topic(_ configuration: NtfyConfiguration) -> some View {
        let display = PhoneTopicDisplay(topic: configuration.topic, isRevealed: isTopicRevealed)
        HStack(spacing: 8) {
            topicField(display)
            Button {
                NSPasteboard.general.clearContents()
                didCopyTopic = NSPasteboard.general.setString(configuration.topic, forType: .string)
            } label: {
                Label(didCopyTopic ? "Copied" : "Copy", systemImage: didCopyTopic ? "checkmark" : "square.on.square")
            }
            .buttonStyle(SnoozyButtonStyle())
            .accessibilityHint("Copies the topic")
        }
        .padding(.vertical, 8)
        SettingsNote(text: serverNote(configuration))
        HStack(spacing: 12) {
            qrCode(configuration)
            SettingsNote(text: display.androidNote)
        }
        .padding(.top, 12)
    }

    private func topicField(_ display: PhoneTopicDisplay) -> some View {
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        return HStack(spacing: 0) {
            Group {
                if isTopicRevealed {
                    Text(display.text).textSelection(.enabled)
                } else {
                    Text(display.text)
                }
            }
            .font(.system(size: 12, design: .monospaced))
            .foregroundStyle(SnoozyColors.ink)
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityLabel(display.spokenTopic)
            Button {
                isTopicRevealed.toggle()
            } label: {
                Image(systemName: isTopicRevealed ? "eye.slash" : "eye")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(SnoozyColors.secondaryText)
                    .frame(width: 32, height: 30)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(display.toggleLabel)
            .accessibilityLabel(display.toggleLabel)
        }
        .padding(.leading, 11)
        .padding(.trailing, 3)
        .frame(height: 32)
        .background(shape.fill(SnoozyColors.inset))
        .overlay(shape.strokeBorder(SnoozyColors.edge, lineWidth: 0.5).allowsHitTesting(false))
    }

    private func serverNote(_ configuration: NtfyConfiguration) -> String {
        let server = configuration.server == NtfyServer.default
            ? "Use ntfy.sh as the server."
            : "Choose \(NtfyServer.displayHost(configuration.server)) as the server in ntfy."
        return "\(server) Keep the topic private. Anyone with it can read your alerts."
    }

    @ViewBuilder
    private func testStatus(_ configuration: NtfyConfiguration) -> some View {
        if phone.testState == .failed {
            SettingsWarning(text: phone.testFailureMessage(configuration))
        } else {
            HStack(spacing: 6) {
                if phone.testState == .sending {
                    ProgressView()
                        .controlSize(.mini)
                        .accessibilityHidden(true)
                    Text("Sending the test…")
                } else if phone.isWorking {
                    SettingsStatusDot(color: SnoozyColors.connected)
                    Text("Working · test sent at \(phone.testSentTime)")
                } else {
                    SettingsStatusDot(color: SnoozyColors.moon, rim: SettingsStyle.waitingRim)
                    Text("Waiting for the test to arrive…")
                }
            }
            .settingsType(12)
            .foregroundStyle(SnoozyColors.secondaryText)
        }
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

    @ViewBuilder
    private func qrCode(_ configuration: NtfyConfiguration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
        Group {
            if !isTopicRevealed {
                Image(systemName: "lock")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(SnoozyColors.secondaryText)
                    .frame(width: 78, height: 78)
                    .background(shape.fill(SnoozyColors.inset))
                    .accessibilityHidden(true)
            } else if let image = NtfyQRCode.image(for: configuration.androidSubscribeLink) {
                Image(nsImage: image)
                    .interpolation(.none)
                    .resizable()
                    .padding(6)
                    .frame(width: 78, height: 78)
                    .background(shape.fill(.white))
                    .accessibilityLabel("QR code that opens your topic in ntfy on Android")
            } else {
                shape.fill(.quaternary)
                    .frame(width: 78, height: 78)
                    .accessibilityHidden(true)
            }
        }
        .overlay(shape.strokeBorder(SnoozyColors.edge, lineWidth: 1))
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

private struct AdvancedFieldStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .labelsHidden()
            .textFieldStyle(.plain)
            .multilineTextAlignment(.trailing)
            .font(.system(size: 12.5))
            .foregroundStyle(SnoozyColors.ink)
            .frame(width: 205, height: 28)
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
