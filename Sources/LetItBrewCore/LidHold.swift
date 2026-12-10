import Foundation

public enum LidHold {
    public enum Action: Equatable, Sendable {
        case none
        case take
        case release
    }

    public static func next(desired: Bool, systemDisabled: Bool, weOwn: Bool) -> Action {
        switch (desired, weOwn, systemDisabled) {
        case (true, true, _):
            return .none
        case (true, false, true):
            return .none
        case (true, false, false):
            return .take
        case (false, true, _):
            return .release
        case (false, false, _):
            return .none
        }
    }
}
