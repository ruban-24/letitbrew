import LetItBrewAppCore
import LetItBrewCore
import SwiftUI

private let slowConnectionCheckDelay: Duration = .milliseconds(500)

struct AgentsSettingsPane: View {
    @EnvironmentObject private var model: LetItBrewAppModel
    @State private var settledHookMessage: String?
    @State private var connectionCheckIsSlow = false

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 3)

    var body: some View {
        SettingsPaneScroll {
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(model.agentHooks) { health in
                    if let agent = AgentID(rawValue: health.id) {
                        WatchedAgentTile(
                            agent: agent,
                            health: health,
                            isWatched: model.isAgentWatched(health.id),
                            isWorking: model.uninstallInProgress
                                || model.updateBlocksOtherActions,
                            setWatched: { model.setAgent(health.id, watched: $0) }
                        )
                    }
                }
            }

            footer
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
            ForEach(agentDetails, id: \.name) { item in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(SnoozyColors.orange)
                        .accessibilityHidden(true)
                    Text("\(item.name): \(item.detail)")
                        .foregroundStyle(SnoozyColors.ink)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .font(.system(size: 12))
            }

            if let message = settledHookMessage {
                Text(message)
                    .font(.system(size: 12))
                    .foregroundStyle(SnoozyColors.ink)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                    .contentTransition(.opacity)
            }

            HStack(alignment: .center, spacing: 12) {
                SettingsNote(text: "Click a tile to connect or disconnect. Snoozy edits only its own hook entries and never reads prompts.")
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

    private var agentDetails: [(name: String, detail: String)] {
        model.agentHooks.compactMap { health in
            let needsRecovery = health.disposition == .disconnectFailed
                || (model.isAgentWatched(health.id) && health.requiresSetupAttention)
            guard needsRecovery, let detail = health.details.first else { return nil }
            return (health.name, detail)
        }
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

private struct WatchedAgentTile: View {
    let agent: AgentID
    let health: AgentHookHealth
    let isWatched: Bool
    let isWorking: Bool
    let setWatched: (Bool) -> Void

    @State private var settledStatus: Status?
    @State private var checkIsSlow = false

    var body: some View {
        AgentTile(
            agent: agent,
            isSelected: isWatched,
            variant: .settings,
            action: { setWatched(!isWatched) }
        ) {
            status
        }
        .disabled(isWorking)
        .help(displayedStatus.text)
        .accessibilityValue(displayedStatus.text)
        .accessibilityHint(isWatched
            ? "Stop watching \(health.name) sessions"
            : "Watch \(health.name) sessions")
        .onAppear {
            if !isChecking { settledStatus = liveStatus }
        }
        .onChange(of: liveStatus) { _, status in
            if !isChecking { settledStatus = status }
        }
        .task(id: isChecking) {
            checkIsSlow = false
            guard isChecking else { return }
            try? await Task.sleep(for: slowConnectionCheckDelay)
            if !Task.isCancelled { checkIsSlow = true }
        }
    }

    private var status: some View {
        HStack(spacing: 4) {
            switch displayedStatus.tone {
            case .progress:
                ProgressView()
                    .controlSize(.mini)
                    .accessibilityHidden(true)
            case .attention:
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(SnoozyColors.orange)
                    .accessibilityHidden(true)
            case .connected:
                Circle()
                    .fill(SettingsStyle.connected)
                    .frame(width: 6, height: 6)
                    .accessibilityHidden(true)
            case .off:
                EmptyView()
            }
            Text(displayedStatus.label)
                .foregroundStyle(labelColor)
                .lineLimit(1)
                .contentTransition(.opacity)
        }
        .animation(.easeInOut(duration: 0.15), value: displayedStatus)
    }

    private var labelColor: Color {
        switch displayedStatus.tone {
        case .connected: SettingsStyle.connectedText
        case .attention: SettingsStyle.attentionText
        case .progress, .off: SnoozyColors.secondaryText
        }
    }

    private enum Tone { case progress, attention, connected, off }

    private struct Status: Equatable {
        let tone: Tone
        let label: String
        let text: String
    }

    private var isChecking: Bool {
        liveStatus.tone == .progress
    }

    private var displayedStatus: Status {
        guard isChecking, !checkIsSlow, let settledStatus else { return liveStatus }
        return settledStatus
    }

    private var liveStatus: Status {
        Status(tone: tone, label: label, text: statusText)
    }

    private var tone: Tone {
        if showsRecovery { return .attention }
        guard isWatched else { return .off }
        return switch health.state {
        case .connecting: .progress
        case .connected: .connected
        case .actionNeeded, .couldNotConnect: .attention
        }
    }

    private var label: String {
        if showsRecovery { return isWatched ? health.state.rawValue : "Couldn’t disconnect" }
        guard isWatched else { return "Connect" }
        return switch health.state {
        case .connecting: "Checking…"
        case .connected: "Connected"
        case .actionNeeded, .couldNotConnect: health.state.rawValue
        }
    }

    private var statusText: String {
        if showsRecovery, let detail = health.details.first {
            return detail
        }
        guard isWatched else { return "Not watched" }
        return switch health.state {
        case .connecting: "Checking…"
        case .connected: "Connected"
        case .actionNeeded, .couldNotConnect: health.state.rawValue
        }
    }

    private var showsRecovery: Bool {
        health.disposition == .disconnectFailed
            || (isWatched && health.requiresSetupAttention)
    }
}
