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
