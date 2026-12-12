import SwiftUI

struct LaunchAtLoginSettingsSection: View {
    @Binding var isOn: Bool
    var isUpdating: Bool
    var actionsBlocked: Bool
    var errorMessage: String?
    var openLoginItems: () -> Void
    var openLoginItemsHint = ""
    @State private var showingError = false

    var body: some View {
        HStack(spacing: 8) {
            Text("Launch Snoozy at login")
                .accessibilityHidden(true)
            Spacer(minLength: 8)
            status
            Toggle("Launch Snoozy at login", isOn: $isOn)
                .labelsHidden()
                .disabled(isUpdating || actionsBlocked)
        }
        .onChange(of: errorMessage) { _, _ in showingError = false }
    }

    private var status: some View {
        ZStack {
            if isUpdating {
                ProgressView()
                    .controlSize(.small)
                    .accessibilityLabel("Updating launch at login")
            } else if let errorMessage {
                Button {
                    showingError = true
                } label: {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                }
                .buttonStyle(.plain)
                .help(errorMessage)
                .accessibilityLabel("Launch at login couldn't be updated")
                .accessibilityHint("Show error details and login item settings")
                .popover(isPresented: $showingError) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Couldn't update launch at login")
                            .font(.headline)
                        ScrollView {
                            Text(errorMessage)
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(maxHeight: 160)
                        Button("Open Login Items…") {
                            showingError = false
                            openLoginItems()
                        }
                        .help(openLoginItemsHint)
                    }
                    .padding()
                    .frame(width: 320)
                }
            }
        }
        .frame(width: 20, height: 20)
    }
}
