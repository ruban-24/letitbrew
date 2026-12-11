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
    case footer
}

public enum MenuSectionOrderPolicy {
    public static func sections(surface: MenuSurface, hasWaiting: Bool) -> [MenuSection] {
        switch surface {
        case .notch:
            [.header, .notices, .board, .keepAwake, .footer]
        case .menu where hasWaiting:
            [.header, .board, .keepAwake, .notices, .footer]
        case .menu:
            [.header, .keepAwake, .notices, .board, .footer]
        }
    }
}

public enum MenuBoardSurfacePolicy {
    public static let notchCardSpacing: CGFloat = 6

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
        surface == .notch && index > 0 && !items[index].isGroupedSession ? notchCardSpacing : 0
    }

    public static func height(for items: [MenuRepositoryLayoutItem], on surface: MenuSurface) -> CGFloat {
        let rows = items.reduce(CGFloat.zero) { $0 + MenuActivityViewportMetrics.height(of: $1) }
        let gaps = items.indices.reduce(CGFloat.zero) { $0 + gap(before: $1, in: items, on: surface) }
        return min(rows + gaps, MenuActivityViewportMetrics.maximumHeight)
    }
}
