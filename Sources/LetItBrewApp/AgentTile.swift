import LetItBrewCore
import SwiftUI

struct AgentTile<Subtitle: View>: View {
    let agent: AgentID
    let isSelected: Bool
    var variant = TileVariant.welcome
    var info: String?
    var isFound = true
    let action: () -> Void
    @ViewBuilder let subtitle: Subtitle

    private var isWelcome: Bool { variant == .welcome }
    private var logoSize: CGFloat { isWelcome ? 26 : 28 }

    var body: some View {
        Button(action: action) {
            VStack(spacing: isWelcome ? 6 : 4) {
                AgentLogo(toolID: agent.rawValue)
                    .foregroundStyle(SnoozyColors.ink)
                    .frame(width: logoSize, height: logoSize)
                    .padding(4)
                    .background(
                        RoundedRectangle(cornerRadius: (logoSize + 8) * 0.26, style: .continuous)
                            .fill(SnoozyColors.logoChip)
                    )
                Text(agent.displayName)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(SnoozyColors.ink)
                    .lineLimit(1)
                Group {
                    if isFound {
                        subtitle
                    } else {
                        Text("Not found")
                    }
                }
                .font(.system(size: isWelcome ? 10.5 : 11))
                .foregroundStyle(SnoozyColors.secondaryText)
            }
            .frame(maxWidth: .infinity)
            .frame(height: isWelcome ? 84 : 86)
            .tileBackground(isSelected: isSelected, variant: .welcome, cornerRadius: isWelcome ? 14 : 12)
            .overlay(alignment: .topTrailing) {
                if isWelcome {
                    TileCheckBadge(isOn: isSelected).padding(8)
                }
            }
            .overlay(alignment: .topLeading) {
                if let info {
                    Text("i")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(SnoozyColors.navy)
                        .frame(width: 16, height: 16)
                        .background(Circle().fill(SnoozyColors.navy.opacity(0.1)))
                        .help(info)
                        .padding(8)
                        .accessibilityLabel(info)
                }
            }
            .opacity(isFound ? 1 : 0.45)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(agent.displayName)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

extension AgentTile where Subtitle == EmptyView {
    init(
        agent: AgentID,
        isSelected: Bool,
        variant: TileVariant = .welcome,
        info: String? = nil,
        isFound: Bool = true,
        action: @escaping () -> Void
    ) {
        self.init(
            agent: agent,
            isSelected: isSelected,
            variant: variant,
            info: info,
            isFound: isFound,
            action: action
        ) { EmptyView() }
    }
}
