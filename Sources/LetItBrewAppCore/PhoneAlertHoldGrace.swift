import Foundation

public struct PhoneAlertHoldGrace: Sendable {
    public static let limit: TimeInterval = 15

    public struct Hold: Equatable, Sendable {
        public var system: Bool
        public var lidClosed: Bool

        public init(system: Bool, lidClosed: Bool) {
            self.system = system
            self.lidClosed = lidClosed
        }

        func union(_ other: Hold) -> Hold {
            Hold(system: system || other.system, lidClosed: lidClosed || other.lidClosed)
        }
    }

    private var kept: Hold?
    private var wanted = Hold(system: false, lidClosed: false)
    private var deadline = Date.distantPast
    private var pollsSending = 0
    public private(set) var generation = 0

    public init() {}

    public var isKeeping: Bool { kept != nil }

    public mutating func hold(
        wanted: Hold,
        applied: Hold,
        sendingToPhone: Bool,
        now: Date
    ) -> Hold {
        self.wanted = wanted
        if let kept {
            if pollsSending > 0, now < deadline {
                if sendingToPhone { pollsSending += 1 }
                return kept.union(wanted)
            }
            self.kept = nil
            return wanted
        }
        let releases = (applied.system && !wanted.system)
            || (applied.lidClosed && !wanted.lidClosed)
        guard releases, sendingToPhone else { return wanted }
        kept = applied
        deadline = now.addingTimeInterval(Self.limit)
        pollsSending = 1
        generation += 1
        return applied.union(wanted)
    }

    public mutating func sendSettled(generation: Int) -> Hold? {
        guard kept != nil, generation == self.generation, pollsSending > 0 else { return nil }
        pollsSending -= 1
        guard pollsSending == 0 else { return nil }
        kept = nil
        return wanted
    }

    public mutating func expire(generation: Int) -> Hold? {
        guard kept != nil, generation == self.generation else { return nil }
        kept = nil
        return wanted
    }

    public mutating func end() {
        kept = nil
        pollsSending = 0
    }
}
