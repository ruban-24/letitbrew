import Foundation

public enum ReasonLog {
    public static func shouldLog(
        reason: String, lastLogged: String?, lastLoggedAt: Date, now: Date,
        throttle: TimeInterval = 30
    ) -> Bool {
        guard let lastLogged else { return true }
        if reason == lastLogged { return false }
        if shape(reason) != shape(lastLogged) { return true }
        return now.timeIntervalSince(lastLoggedAt) >= throttle
    }

    static func shape(_ reason: String) -> String {
        guard let range = reason.range(of: #"releasing in \d+s"#, options: .regularExpression) else {
            return reason
        }
        return reason.replacingCharacters(in: range, with: "releasing in Ns")
    }
}
