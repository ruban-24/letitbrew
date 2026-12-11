import Foundation

public struct AwakeStretch: Equatable, Sendable {
    public private(set) var currentStart: Date?
    public private(set) var lastStretch: DateInterval?

    public init() {}

    public mutating func record(holding: Bool, at now: Date) {
        switch (holding, currentStart) {
        case (true, nil):
            currentStart = now
        case (false, let start?):
            lastStretch = DateInterval(start: start, end: max(start, now))
            currentStart = nil
        default:
            break
        }
    }

    public static func format(_ duration: TimeInterval) -> String {
        let minutes = Int(max(duration, 0) / 60)
        guard minutes > 0 else { return "<1m" }
        guard minutes >= 60 else { return "\(minutes)m" }
        return "\(minutes / 60)h \(minutes % 60)m"
    }
}
