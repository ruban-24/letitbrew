import CoreGraphics

public enum MenuSurface: Equatable, Sendable {
    case menu
    case notch
}

public enum MenuSection: Hashable, Sendable {
    case header
    case keepAwake
    case notices
    case board
    case alertsTip
    case footer
}

public enum MenuSectionOrderPolicy {
    public static func sections(surface: MenuSurface, hasWaiting: Bool) -> [MenuSection] {
        switch surface {
        case .notch:
            [.header, .notices, .board, .keepAwake, .alertsTip, .footer]
        case .menu where hasWaiting:
            [.header, .board, .keepAwake, .notices, .alertsTip, .footer]
        case .menu:
            [.header, .keepAwake, .notices, .board, .alertsTip, .footer]
        }
    }
}

public enum MenuBoardSurfacePolicy {
    public static let notchCardSpacing: CGFloat = 6
    public static let menuWaitingCardSpacing: CGFloat = 4

    public static func items(
        _ items: [MenuRepositoryLayoutItem],
        on surface: MenuSurface
    ) -> [MenuRepositoryLayoutItem] {
        guard surface == .notch else { return items }
        return items.filter {
            if case .section = $0 { return false }
            return true
        }
    }

    public static func gap(
        before index: Int,
        in items: [MenuRepositoryLayoutItem],
        on surface: MenuSurface
    ) -> CGFloat {
        guard index > 0 else { return 0 }
        return switch surface {
        case .notch: items[index].isGroupedSession ? 0 : notchCardSpacing
        case .menu: isWaitingCard(items[index - 1]) && isWaitingCard(items[index]) ? menuWaitingCardSpacing : 0
        }
    }

    public static func showsDivider(
        before index: Int,
        in items: [MenuRepositoryLayoutItem],
        on surface: MenuSurface
    ) -> Bool {
        surface == .menu && index > 0 && isFlatRow(items[index - 1]) && isFlatRow(items[index])
    }

    private static func isWaitingCard(_ item: MenuRepositoryLayoutItem) -> Bool {
        guard case .session(let row, _, _) = item else { return false }
        return row.session.isWaiting
    }

    private static func isFlatRow(_ item: MenuRepositoryLayoutItem) -> Bool {
        switch item {
        case .session(let row, _, let isGrouped): !isGrouped && !row.session.isWaiting
        case .hold: true
        case .section, .header: false
        }
    }

    public static func height(for items: [MenuRepositoryLayoutItem], on surface: MenuSurface) -> CGFloat {
        let rows = items.reduce(CGFloat.zero) { $0 + MenuActivityViewportMetrics.height(of: $1) }
        let gaps = items.indices.reduce(CGFloat.zero) { $0 + gap(before: $1, in: items, on: surface) }
        return min(rows + gaps, MenuActivityViewportMetrics.maximumHeight)
    }
}
