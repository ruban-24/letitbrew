import LetItBrewAppCore
import LetItBrewCore
import SwiftUI

private let slowConnectionCheckDelay: Duration = .milliseconds(500)

struct AgentsSettingsPane: View {
    @EnvironmentObject private var model: LetItBrewAppModel
    @State private var settledHookMessage: String?
    @State private var connectionCheckIsSlow = false

    private var shelf: [AgentShelfItem] {
        model.agentHooks.compactMap { health in
            guard let agent = AgentID(rawValue: health.id) else { return nil }
            return .watching(
                agent,
                isWatched: model.isAgentWatched(health.id),
                state: health.state,
                disposition: health.disposition,
                details: health.details
            )
        }
    }

    var body: some View {
        SettingsPaneScroll {
            AgentShelf(items: shelf, variant: .settings) {
                model.setAgent($0.agent.rawValue, watched: !$0.isOutlined)
            }
            .disabled(model.uninstallInProgress || model.updateBlocksOtherActions)

            footer
                .padding(.top, 5)
        }
        .onAppear {
            settledHookMessage = displayedHookMessage
            model.refreshCodexTrustIfNeeded()
        }
        .onChange(of: displayedHookMessage) { _, message in
            if !model.hookActionInProgress { settledHookMessage = message }
        }
        .onChange(of: model.hookActionInProgress) { _, inProgress in
            if !inProgress { settledHookMessage = displayedHookMessage }
        }
        .task(id: model.hookActionInProgress) {
            connectionCheckIsSlow = false
            guard model.hookActionInProgress else { return }
            try? await Task.sleep(for: slowConnectionCheckDelay)
            if !Task.isCancelled { connectionCheckIsSlow = true }
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(shelf.filter(\.needsAttention)) { item in
                if let detail = item.recoveryDetail {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(SnoozyColors.orange)
                            .accessibilityHidden(true)
                        Text("\(item.agent.displayName): \(detail)")
                            .foregroundStyle(SnoozyColors.ink)
                            .textSelection(.enabled)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .font(.system(size: 12))
                }
            }

            if let message = settledHookMessage {
                Text(message)
                    .font(.system(size: 12))
                    .foregroundStyle(SnoozyColors.ink)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                    .contentTransition(.opacity)
            }

            HStack(alignment: .center, spacing: 16) {
                SettingsNote(text: "Click an agent to connect or disconnect. Disconnected agents stay hidden and cannot keep your Mac awake. Snoozy changes only its own hooks and never reads prompts.")
                Button {
                    model.refreshAgentConnections()
                } label: {
                    Label("Refresh Connections", systemImage: "arrow.clockwise")
                }
                .buttonStyle(SnoozyButtonStyle())
                .fixedSize()
                .disabled(
                    connectionCheckIsSlow
                        || model.uninstallInProgress
                        || model.updateBlocksOtherActions
                        || !model.agentHooks.contains {
                            model.isAgentWatched($0.id) || $0.disposition == .disconnectFailed
                        }
                )
                .help("Check watched agent connections again")
                .accessibilityHint("Retry failed cleanup and check watched agent connections again")
            }
        }
        .animation(.easeInOut(duration: 0.15), value: settledHookMessage)
    }

    private var displayedHookMessage: String? {
        AgentConnectionMessagePolicy.displayedMessage(
            operationMessage: model.hookMessage,
            connections: model.agentHooks.map {
                AgentConnectionMessageInput(
                    name: $0.name,
                    state: $0.state,
                    disposition: $0.disposition
                )
            }
        )
    }
}
