import Foundation
import LetItBrewCore

public struct MenuKeepAwakeRunningPresentation: Equatable, Sendable {
    public let status: String
    public let timeLeft: String?
    public let detail: String
    public let canExtend: Bool

    public var title: String {
        timeLeft.map { "\(status) · \($0) left" } ?? "\(status) · No time limit"
    }
}

public enum MenuKeepAwakePresentationPolicy {
    public static let pausedCaption = "Starting one turns Let It Brew back on."

    public static func running(
        _ session: ManualSessionRecord,
        now: Date,
        isHeldBack: Bool,
        formatTime: (Date) -> String
    ) -> MenuKeepAwakeRunningPresentation {
        MenuKeepAwakeRunningPresentation(
            status: isHeldBack ? "Held back" : "Awake",
            timeLeft: session.timeLeft(at: now),
            detail: session.deadline.map { "Until \(formatTime($0))" } ?? "Until you end it",
            canExtend: session.deadline != nil
        )
    }

    public static func headerDetail(
        session: ManualSessionRecord?,
        isKeepingAwake: Bool,
        isHeldBack: Bool,
        rows: [MenuSessionPresentation],
        holdCount: Int,
        now: Date,
        formatTime: (Date) -> String
    ) -> String? {
        guard let session, !session.isExpired(at: now) else { return nil }
        if isHeldBack { return "Your keep-awake session is held back" }
        guard isKeepingAwake else { return nil }
        var parts = [session.deadline.map {
            "You asked to keep it awake until \(formatTime($0))"
        } ?? "You asked to keep it awake"]
        let waiting = rows.count(where: \.isWaiting)
        if rows.contains(where: \.isWorking) || holdCount > 0 {
            parts.append(MenuHeaderDetailCopy.resolve(context: .awake, rows: rows, holdCount: holdCount))
        } else if waiting > 0 {
            parts.append("\(waiting) waiting")
        }
        return parts.joined(separator: " · ")
    }
}
