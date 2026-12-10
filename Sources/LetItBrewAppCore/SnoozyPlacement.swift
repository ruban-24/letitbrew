public enum SnoozyHome: String, Equatable, Sendable, CaseIterable {
    case menuBar
    case notch

    public static let `default`: SnoozyHome = .menuBar

    public init(storedValue: String?) {
        self = storedValue.flatMap(Self.init(rawValue:)) ?? .default
    }

    public var displayName: String {
        switch self {
        case .menuBar: "Menu bar"
        case .notch: "Notch"
        }
    }
}

public enum SnoozyPlacement: Equatable, Sendable {
    case menuBar
    case notch
    case hidden

    public static func resolve(
        home: SnoozyHome,
        builtInHasNotch: Bool,
        builtInIsOnAndMain: Bool,
        activeSpaceIsFullScreen: Bool
    ) -> SnoozyPlacement {
        guard home == .notch, builtInHasNotch, builtInIsOnAndMain else { return .menuBar }
        return activeSpaceIsFullScreen ? .hidden : .notch
    }
}
