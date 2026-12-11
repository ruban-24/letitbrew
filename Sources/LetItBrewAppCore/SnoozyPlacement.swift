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

    public static func resolve(
        home: SnoozyHome,
        builtInHasNotch: Bool,
        builtInIsOnAndMain: Bool
    ) -> SnoozyPlacement {
        home == .notch && builtInHasNotch && builtInIsOnAndMain ? .notch : .menuBar
    }
}
