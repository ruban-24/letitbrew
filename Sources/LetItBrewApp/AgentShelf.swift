import LetItBrewAppCore
import LetItBrewCore
import SwiftUI

struct AgentShelf: View {
    let items: [AgentShelfItem]
    var variant = TileVariant.welcome
    let action: (AgentShelfItem) -> Void

    static let slowCheckDelay: Duration = .milliseconds(500)
    private static let firstShelfCount = 5
    private static let copilotShare: CGFloat = 1.22

    private var metrics: AgentShelfMetrics { .init(variant: variant) }

    var body: some View {
        VStack(spacing: metrics.shelfSpacing) {
            shelf(Array(items.prefix(Self.firstShelfCount)), width: metrics.width)
            shelf(Array(items.dropFirst(Self.firstShelfCount)), width: metrics.width * 0.82)
        }
        .frame(maxWidth: .infinity)
    }

    private func shelf(_ items: [AgentShelfItem], width: CGFloat) -> some View {
        let shares = items.map { $0.agent == .copilot ? Self.copilotShare : 1 }
        let unit = (width - metrics.sideInset * 2) / max(shares.reduce(0, +), 1)
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        return HStack(alignment: .top, spacing: 0) {
            ForEach(Array(zip(items, shares)), id: \.0.id) { item, share in
                AgentShelfButton(item: item, variant: variant, metrics: metrics) { action(item) }
                    .frame(width: unit * share)
            }
        }
        .padding(.top, metrics.topInset)
        .padding(.bottom, metrics.bottomInset)
        .frame(width: width)
        .background {
            shape
                .fill(metrics.panel)
                .shadow(color: SnoozyColors.shelfShadow, radius: 7, y: 6)
        }
        .overlay {
            shape
                .strokeBorder(
                    LinearGradient(
                        stops: [
                            .init(color: .white.opacity(0.22), location: 0),
                            .init(color: .clear, location: 0.12),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1
                )
                .allowsHitTesting(false)
        }
        .overlay(shape.strokeBorder(SnoozyColors.shelfEdge, lineWidth: 0.7).allowsHitTesting(false))
    }
}

private struct AgentShelfMetrics {
    let variant: TileVariant

    private var isWelcome: Bool { variant == .welcome }
    var panel: Color { isWelcome ? SnoozyColors.shelf : SnoozyColors.card }
    var width: CGFloat { isWelcome ? 554 : 612 }
    var shelfSpacing: CGFloat { isWelcome ? 20 : 18 }
    var sideInset: CGFloat { isWelcome ? 9 : 12 }
    var topInset: CGFloat { isWelcome ? 18 : 21 }
    var bottomInset: CGFloat { isWelcome ? 15 : 19 }
    var wellSide: CGFloat { isWelcome ? 64 : 70 }
    var wellRadius: CGFloat { isWelcome ? 17 : 18 }
    var nameGap: CGFloat { isWelcome ? 9 : 10 }
    var nameSize: CGFloat { isWelcome ? 12 : 13 }
    var nameHeight: CGFloat { isWelcome ? 16 : 17 }
    var statusSize: CGFloat { isWelcome ? 11.5 : 12 }
}

private struct AgentShelfButton: View {
    let item: AgentShelfItem
    let variant: TileVariant
    let metrics: AgentShelfMetrics
    let action: () -> Void

    @State private var settledItem: AgentShelfItem?
    @State private var checkIsSlow = false
    @State private var isHovered = false
    @State private var showsTrustHint = false
    @Environment(\.isEnabled) private var isEnabled

    private var isChecking: Bool { item.state == .checking }

    private var shown: AgentShelfItem {
        guard isChecking, !checkIsSlow, let settledItem else { return item }
        return settledItem
    }

    var body: some View {
        agentButton
            .frame(maxWidth: .infinity)
            .overlay(alignment: .top) {
                if item.agent == .codex, item.state != .notFound {
                    CodexTrustHint(isShown: $showsTrustHint, panel: metrics.panel)
                        .offset(x: -29, y: -9)
                }
            }
            .zIndex(showsTrustHint ? 1 : 0)
            .onAppear {
                if !isChecking { settledItem = item }
            }
            .onChange(of: item) { _, item in
                if item.state != .checking { settledItem = item }
            }
            .task(id: isChecking) {
                checkIsSlow = false
                guard isChecking else { return }
                try? await Task.sleep(for: AgentShelf.slowCheckDelay)
                if !Task.isCancelled { checkIsSlow = true }
            }
    }

    @ViewBuilder private var agentButton: some View {
        let button = Button(action: action) {
            VStack(spacing: 0) {
                well
                Text(shown.agent.displayName)
                    .font(.system(size: metrics.nameSize, weight: .semibold))
                    .foregroundStyle(shown.state == .notFound ? SnoozyColors.secondaryText : SnoozyColors.ink)
                    .lineLimit(1)
                    .frame(height: metrics.nameHeight)
                    .padding(.top, metrics.nameGap)
                status
                    .frame(height: 15)
                    .padding(.top, 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(AgentShelfButtonStyle())
        .disabled(!item.isEnabled)
        .onHover { isHovered = $0 }

        switch variant {
        case .welcome:
            button
                .accessibilityLabel(shown.agent.displayName)
                .accessibilityValue(shown.spokenStatus)
                .accessibilityAddTraits(shown.mark == .tick || shown.mark == .lock ? .isSelected : [])
        case .settings:
            button
                .help(shown.help)
                .accessibilityLabel("Watch \(shown.agent.displayName)")
                .accessibilityAddTraits(.isToggle)
                .accessibilityValue(shown.spokenStatus)
                .accessibilityHint(item.isOutlined
                    ? "Stop watching \(shown.agent.displayName) sessions"
                    : "Watch \(shown.agent.displayName) sessions")
        }
    }

    private var well: some View {
        let shape = RoundedRectangle(cornerRadius: metrics.wellRadius, style: .continuous)
        let isPi = shown.agent == .pi
        return AgentLogo(toolID: shown.agent.rawValue)
            .frame(width: 48, height: 48)
            .frame(width: metrics.wellSide, height: metrics.wellSide)
            .background {
                shape
                    .fill(AgentLogo.wellFill(toolID: shown.agent.rawValue, light: .white))
                    .shadow(color: SnoozyColors.shelfWellShadow, radius: 2.5, y: 2)
            }
            .overlay(shape.strokeBorder(isPi ? SnoozyColors.piWellEdge : SnoozyColors.shelfWellEdge, lineWidth: 0.5))
            .overlay {
                if shown.isOutlined || (isHovered && isEnabled && item.isEnabled) {
                    shape.inset(by: -4).strokeBorder(outline, lineWidth: 2)
                }
            }
            .overlay(alignment: .top) {
                mark.offset(x: 29, y: -5)
            }
    }

    private var outline: Color {
        variant == .welcome ? SnoozyColors.button : SnoozyColors.accent
    }

    @ViewBuilder private var mark: some View {
        switch shown.mark {
        case .ring:
            Circle()
                .fill(metrics.panel)
                .overlay(Circle().strokeBorder(SnoozyColors.shelfRing, lineWidth: 1.25))
                .frame(width: 20, height: 20)
        case .tick:
            Image(systemName: "checkmark")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(SnoozyColors.buttonInk)
                .frame(width: 20, height: 20)
                .background(Circle().fill(SnoozyColors.button))
                .background(Circle().inset(by: -2).fill(metrics.panel))
        case .lock:
            Image(systemName: "lock")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(SnoozyColors.secondaryText)
                .frame(width: 22, height: 22)
                .background(Circle().fill(SnoozyColors.neutralButton))
                .background(Circle().inset(by: -1.5).fill(metrics.panel))
                .frame(width: 20, height: 20)
        case nil:
            EmptyView()
        }
    }

    private var status: some View {
        HStack(spacing: 5) {
            switch shown.state {
            case .connected:
                Circle()
                    .fill(SnoozyColors.connected)
                    .frame(width: 6, height: 6)
            case .checking:
                ProgressView()
                    .controlSize(.mini)
            case .needsAttention:
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(SnoozyColors.needsYouText)
            case .available, .selected, .notFound, .disconnected:
                EmptyView()
            }
            Text(shown.status)
                .fontWeight(shown.state == .connected ? .semibold : .regular)
                .foregroundStyle(statusInk)
                .lineLimit(1)
                .contentTransition(.opacity)
        }
        .font(.system(size: metrics.statusSize))
        .animation(.easeInOut(duration: 0.15), value: shown)
    }

    private var statusInk: Color {
        switch shown.state {
        case .connected: SnoozyColors.connectedText
        case .needsAttention: SnoozyColors.needsYouText
        case .available, .selected, .notFound, .disconnected, .checking: SnoozyColors.secondaryText
        }
    }
}

private struct AgentShelfButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.75 : 1)
            .modifier(SnoozyFocusRing(shape: RoundedRectangle(cornerRadius: 10, style: .continuous)))
    }
}

private struct CodexTrustHint: View {
    @Binding var isShown: Bool
    let panel: Color
    @State private var isHovered = false
    @FocusState private var isFocused: Bool

    var body: some View {
        Button {
            isShown = true
        } label: {
            Image(systemName: "info.circle")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(SnoozyColors.secondaryText)
                .frame(width: 16, height: 16)
                .background(Circle().inset(by: -2).fill(panel))
                .modifier(SnoozyFocusRing(shape: Circle()))
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
        .focused($isFocused)
        .onHover {
            isHovered = $0
            isShown = isHovered || isFocused
        }
        .onChange(of: isFocused) { isShown = isHovered || isFocused }
        .accessibilityLabel("Trust once in Codex")
        .accessibilityHint("Choose Trust the next time Codex asks about Snoozy.")
        .overlay(alignment: .topLeading) {
            if isShown {
                Text("Trust once in Codex. Choose Trust the next time Codex asks about Snoozy.")
                    .font(.system(size: 12))
                    .foregroundStyle(SnoozyColors.ink)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(10)
                    .frame(width: 196, alignment: .leading)
                    .background {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(SnoozyColors.card)
                            .shadow(color: SnoozyColors.hintShadow, radius: 8, y: 4)
                    }
                    .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(SnoozyColors.edge, lineWidth: 0.5))
                    .offset(y: 31)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }
}
