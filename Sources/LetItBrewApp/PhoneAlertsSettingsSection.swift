import LetItBrewAppCore
import SwiftUI

struct PhoneAlertsSettingsSection: View {
    @ObservedObject var phone: PhoneAlerts
    @State private var serverText = ""
    @State private var tokenText = ""
    @State private var advancedExpanded = false
    @FocusState private var focusedField: Field?

    private enum Field {
        case server
        case token
    }

    var body: some View {
        Section {
            if phone.isOn, let configuration = phone.configuration {
                if phone.isWorking {
                    working(configuration)
                } else {
                    settingUp(configuration)
                }
            } else {
                notSetUp
            }
        } header: {
            Text("On your phone")
        } footer: {
            if !phone.isWorking {
                Text("Phone alerts go out only when you're away from your Mac.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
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

    private var notSetUp: some View {
        statusRow(
            Text("Get alerts on your phone through the free ntfy app."),
            button: Button("Set Up") { phone.setUp() }
        )
    }

    @ViewBuilder
    private func settingUp(_ configuration: NtfyConfiguration) -> some View {
        statusRow(
            testFailure(configuration) ?? Text("Waiting for a test to arrive…"),
            button: Button(phone.hasSentTest ? "Turn Off" : "Cancel") { phone.cancel() }
        )

        VStack(alignment: .leading, spacing: 10) {
            step(1) {
                Text("Get the free **ntfy** app on your phone.")
            }
            step(2) {
                Text("In ntfy, tap **+** and type this topic exactly:")
                Text(configuration.topic)
                    .font(.system(size: 17, weight: .semibold, design: .monospaced))
                    .textSelection(.enabled)
                    .padding(.vertical, 2)
                serverNote(configuration)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            step(3) {
                Text("Tap **Send Test**.")
                sendTestButton
                    .buttonStyle(.borderedProminent)
                    .padding(.top, 2)
            }
            HStack(spacing: 12) {
                qrCode(configuration, size: 84)
                Text("On Android, scan this to open the topic in ntfy.")
                    .foregroundStyle(.secondary)
            }
            .padding(.top, 2)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, 4)

        Text("Advanced")
        advancedFields
    }

    @ViewBuilder
    private func working(_ configuration: NtfyConfiguration) -> some View {
        statusRow(
            testFailure(configuration) ?? workingStatus,
            button: Button("Turn Off") { phone.turnOff() }
        )

        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Your topic")
                Text(configuration.topic)
                    .monospaced()
                    .textSelection(.enabled)
                Text("Type it into ntfy on another phone.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            sendTestButton
        }

        Toggle(isOn: $phone.alwaysSendToPhone) {
            Text("Always send to phone")
            Text("Otherwise only when the lid is closed, the screen is locked, or you've been away for 5 minutes.")
        }

        DisclosureGroup(isExpanded: $advancedExpanded) {
            advancedFields
        } label: {
            HStack {
                Text("Advanced")
                Spacer()
                Text(NtfyServer.displayHost(phone.server))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func statusRow(_ status: Text, button: Button<Text>) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Phone alerts")
                status
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            button
        }
    }

    private func step<Content: View>(_ number: Int, @ViewBuilder _ content: () -> Content) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("\(number).")
                .fontWeight(.medium)
                .monospacedDigit()
            VStack(alignment: .leading, spacing: 4, content: content)
        }
    }

    private func serverNote(_ configuration: NtfyConfiguration) -> Text {
        let warning = "Anyone with this topic can read your alerts, so keep it to yourself."
        guard configuration.server == NtfyServer.default else {
            return Text("Choose \(NtfyServer.displayHost(configuration.server)) as the server in ntfy. \(warning)")
        }
        return Text("Leave the server as ntfy.sh. \(warning)")
    }

    private var workingStatus: Text {
        let time = (phone.testSentAt ?? Date()).formatted(date: .omitted, time: .shortened)
        return Text(Image(systemName: "circle.fill")).font(.system(size: 7)).foregroundColor(.green)
            + Text(" Working · test sent at \(time)")
    }

    private func testFailure(_ configuration: NtfyConfiguration) -> Text? {
        guard phone.testState == .failed else { return nil }
        return Text("The test didn't reach \(NtfyServer.displayHost(configuration.server)). Check your connection and try again.")
    }

    private var sendTestButton: some View {
        Button(phone.testState == .sending ? "Sending…" : "Send Test") {
            commitServer()
            commitToken()
            phone.sendTest()
        }
        .disabled(phone.testState == .sending)
    }

    private func qrCode(_ configuration: NtfyConfiguration, size: CGFloat) -> some View {
        Group {
            if let image = NtfyQRCode.image(for: configuration.androidSubscribeLink) {
                Image(nsImage: image)
                    .interpolation(.none)
                    .resizable()
                    .padding(5)
                    .background(.white, in: RoundedRectangle(cornerRadius: 6))
            } else {
                RoundedRectangle(cornerRadius: 6).fill(.quaternary)
            }
        }
        .frame(width: size, height: size)
        .accessibilityLabel("QR code that opens your topic in ntfy on Android")
    }

    @ViewBuilder
    private var advancedFields: some View {
        LabeledContent("Server") {
            TextField("Server", text: $serverText, prompt: Text(NtfyServer.default.absoluteString))
                .labelsHidden()
                .focused($focusedField, equals: .server)
                .onSubmit(commitServer)
                .frame(maxWidth: 220)
        }
        .padding(.leading, 16)

        LabeledContent {
            SecureField("Access token", text: $tokenText, prompt: Text("Optional"))
                .labelsHidden()
                .focused($focusedField, equals: .token)
                .onSubmit(commitToken)
                .frame(maxWidth: 220)
        } label: {
            Text("Access token")
            Text("Only for your own server. Kept in your Keychain.")
        }
        .padding(.leading, 16)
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
