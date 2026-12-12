import Foundation

public struct MenuDurationText: Equatable, Sendable {
    public let text: String
    public let clock: String?
    public let spoken: String

    public init(_ interval: TimeInterval) {
        let total = max(0, Int(interval)) / 60
        let hours = total / 60
        let minutes = total % 60
        if hours >= 24 {
            text = "\(hours / 24)d"
            clock = nil
            spoken = Self.count(hours / 24, "day")
        } else if hours > 0 {
            text = minutes == 0 ? "\(hours)h" : "\(hours)h \(minutes)m"
            clock = "\(hours):\(minutes < 10 ? "0" : "")\(minutes)"
            spoken = minutes == 0
                ? Self.count(hours, "hour")
                : "\(Self.count(hours, "hour")) \(Self.count(minutes, "minute"))"
        } else {
            text = minutes == 0 ? "<1m" : "\(minutes)m"
            clock = nil
            spoken = minutes == 0 ? "less than one minute" : Self.count(minutes, "minute")
        }
    }

    private static func count(_ value: Int, _ unit: String) -> String {
        "\(value) \(unit)\(value == 1 ? "" : "s")"
    }
}
