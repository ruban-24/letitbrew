import Testing
import Foundation
@testable import LetItBrewCore

@Test func firstReasonAlwaysLogs() {
    let now = Date()
    #expect(ReasonLog.shouldLog(reason: "2 working", lastLogged: nil,
                                lastLoggedAt: .distantPast, now: now))
}

@Test func identicalReasonNeverLogsAgain() {
    let now = Date()
    #expect(!ReasonLog.shouldLog(reason: "2 working", lastLogged: "2 working",
                                 lastLoggedAt: now, now: now))
}

@Test func countdownTickWithinThrottleWindowIsSuppressed() {
    let start = Date()
    #expect(!ReasonLog.shouldLog(
        reason: "all idle, releasing in 213s",
        lastLogged: "all idle, releasing in 214s",
        lastLoggedAt: start, now: start.addingTimeInterval(1)))
}

@Test func countdownTickPastThrottleWindowLogsAgain() {
    let start = Date()
    #expect(ReasonLog.shouldLog(
        reason: "all idle, releasing in 184s",
        lastLogged: "all idle, releasing in 214s",
        lastLoggedAt: start, now: start.addingTimeInterval(30)))
}

@Test func enteringTheCountdownLogsImmediately() {
    let now = Date()
    #expect(ReasonLog.shouldLog(
        reason: "all idle, releasing in 300s", lastLogged: "2 working",
        lastLoggedAt: now, now: now))
}

@Test func leavingTheCountdownLogsImmediately() {
    let now = Date()
    #expect(ReasonLog.shouldLog(
        reason: "all agents idle", lastLogged: "all idle, releasing in 1s",
        lastLoggedAt: now, now: now.addingTimeInterval(1)))
}

@Test func sessionCountChangeLogsImmediatelyEvenThoughItIsANumber() {
    let now = Date()
    #expect(ReasonLog.shouldLog(reason: "3 working", lastLogged: "2 working",
                                lastLoggedAt: now, now: now))
}

@Test func shapeBlanksOnlyTheCountdownNumber() {
    #expect(ReasonLog.shape("all idle, releasing in 214s")
            == ReasonLog.shape("all idle, releasing in 1s"))
    #expect(ReasonLog.shape("2 working") == "2 working")
    #expect(ReasonLog.shape("battery 19%") == "battery 19%")
}
