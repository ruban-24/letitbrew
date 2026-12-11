import Foundation
import LetItBrewCore

public protocol LetItBrewPausePersisting: Sendable {
    func loadPause() -> Bool
    func savePause(_ isPaused: Bool)
}

public protocol ManualSessionPersisting: Sendable {
    func loadManualSession() -> ManualSessionRecord?
    func saveManualSession(_ record: ManualSessionRecord?)
}

public struct NoManualSessionPersistence: ManualSessionPersisting {
    public init() {}
    public func loadManualSession() -> ManualSessionRecord? { nil }
    public func saveManualSession(_ record: ManualSessionRecord?) {}
}

public enum ManualSessionLength: Equatable, Sendable {
    case duration(TimeInterval)
    case until(Date)
    case indefinitely

    public static let presets: [(label: String, length: ManualSessionLength)] = [
        ("30m", .duration(30 * 60)),
        ("1h", .duration(3_600)),
        ("2h", .duration(2 * 3_600)),
        ("4h", .duration(4 * 3_600)),
    ]
}

public enum ManualSessionUntil {
    public static func deadline(for time: Date, now: Date, calendar: Calendar = .current) -> Date {
        let parts = calendar.dateComponents([.hour, .minute], from: time)
        return calendar.nextDate(
            after: now,
            matching: DateComponents(hour: parts.hour, minute: parts.minute, second: 0),
            matchingPolicy: .nextTime
        ) ?? now
    }

    public static func dayWord(for deadline: Date, now: Date, calendar: Calendar = .current) -> String {
        guard calendar.isDate(deadline, inSameDayAs: now) else { return "tomorrow" }
        return calendar.component(.hour, from: deadline) < 18 ? "today" : "tonight"
    }

    public static func dayWord(forPicked time: Date, now: Date, calendar: Calendar = .current) -> String {
        dayWord(for: deadline(for: time, now: now, calendar: calendar), now: now, calendar: calendar)
    }

    public static func defaultTime(now: Date) -> Date {
        let halfHour: TimeInterval = 30 * 60
        let later = now.addingTimeInterval(2 * 3_600)
        return Date(timeIntervalSinceReferenceDate:
            (later.timeIntervalSinceReferenceDate / halfHour).rounded(.up) * halfHour)
    }
}

public struct LetItBrewHoldIntent: Equatable, Sendable {
    public let system: Bool
    public let lidClosed: Bool
    public let display: Bool

    public init(system: Bool, lidClosed: Bool, display: Bool = false) {
        self.system = system
        self.lidClosed = lidClosed
        self.display = display
    }
}

public struct LetItBrewPauseController: Sendable {
    private let persistence: any LetItBrewPausePersisting
    private let manualSessions: any ManualSessionPersisting
    private let bootSessionID: String?
    public private(set) var isPaused: Bool
    public private(set) var manualSession: ManualSessionRecord?

    public init(
        persistence: any LetItBrewPausePersisting,
        manualSessions: any ManualSessionPersisting = NoManualSessionPersistence(),
        bootSessionID: String? = nil,
        now: Date = Date()
    ) {
        self.persistence = persistence
        self.manualSessions = manualSessions
        self.bootSessionID = bootSessionID
        isPaused = persistence.loadPause()
        if let stored = manualSessions.loadManualSession() {
            if !isPaused, let bootSessionID,
               stored.isLive(at: now, bootSessionID: bootSessionID) {
                manualSession = stored
            } else {
                manualSessions.saveManualSession(nil)
            }
        }
    }

    public mutating func pause() {
        isPaused = true
        persistence.savePause(true)
        endManualSession()
    }

    public mutating func resume() {
        isPaused = false
        persistence.savePause(false)
    }

    public mutating func startManualSession(_ length: ManualSessionLength, now: Date) {
        let deadline: Date?
        switch length {
        case .duration(let interval): deadline = now.addingTimeInterval(interval)
        case .until(let date): deadline = date
        case .indefinitely: deadline = nil
        }
        if let deadline, deadline <= now { return }
        if isPaused { resume() }
        setManualSession(ManualSessionRecord(
            startedAt: now, deadline: deadline, bootSessionID: bootSessionID ?? ""
        ))
    }

    public mutating func extendManualSession(now: Date) {
        guard var session = manualSession, let deadline = session.deadline,
              !session.isExpired(at: now)
        else { return }
        session.deadline = deadline.addingTimeInterval(3_600)
        setManualSession(session)
    }

    public mutating func endManualSession() {
        guard manualSession != nil else { return }
        setManualSession(nil)
    }

    public mutating func expireManualSession(at now: Date) {
        guard manualSession?.isExpired(at: now) == true else { return }
        setManualSession(nil)
    }

    public func manualSessionDemand(at now: Date) -> KeepAwakeDemand? {
        guard let manualSession, !manualSession.isExpired(at: now) else { return nil }
        return manualSession.demand
    }

    private mutating func setManualSession(_ session: ManualSessionRecord?) {
        manualSession = session
        manualSessions.saveManualSession(session)
    }

    public func resolve(
        systemHold: Bool,
        lidClosedHold: Bool,
        displayHold: Bool = false
    ) -> LetItBrewHoldIntent {
        guard !isPaused else {
            return LetItBrewHoldIntent(
                system: false,
                lidClosed: false,
                display: false
            )
        }
        return LetItBrewHoldIntent(
            system: systemHold,
            lidClosed: lidClosedHold,
            display: displayHold
        )
    }
}
