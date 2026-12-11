import Foundation
import Testing
@testable import LetItBrewAppCore

private let sevenPM = Date(timeIntervalSince1970: 1_765_476_000)

@Test func takingTheHoldStartsTheStretch() {
    var stretch = AwakeStretch()
    #expect(stretch.currentStart == nil)
    stretch.record(holding: true, at: sevenPM)
    #expect(stretch.currentStart == sevenPM)
    #expect(stretch.lastStretch == nil)
}

@Test func stillHoldingKeepsTheFirstStartTime() {
    var stretch = AwakeStretch()
    stretch.record(holding: true, at: sevenPM)
    stretch.record(holding: true, at: sevenPM.addingTimeInterval(60))
    #expect(stretch.currentStart == sevenPM)
}

@Test func releasingTheHoldEndsTheStretchAndRemembersItAsTheLastOne() {
    var stretch = AwakeStretch()
    stretch.record(holding: true, at: sevenPM)
    stretch.record(holding: false, at: sevenPM.addingTimeInterval(5_160))
    #expect(stretch.currentStart == nil)
    #expect(stretch.lastStretch == DateInterval(start: sevenPM, end: sevenPM.addingTimeInterval(5_160)))
}

@Test func aNewStretchKeepsTheLastOneUntilItEnds() {
    var stretch = AwakeStretch()
    stretch.record(holding: true, at: sevenPM)
    stretch.record(holding: false, at: sevenPM.addingTimeInterval(600))
    stretch.record(holding: true, at: sevenPM.addingTimeInterval(900))
    #expect(stretch.currentStart == sevenPM.addingTimeInterval(900))
    #expect(stretch.lastStretch == DateInterval(start: sevenPM, end: sevenPM.addingTimeInterval(600)))
    stretch.record(holding: false, at: sevenPM.addingTimeInterval(1_200))
    #expect(stretch.lastStretch == DateInterval(
        start: sevenPM.addingTimeInterval(900),
        end: sevenPM.addingTimeInterval(1_200)
    ))
}

@Test func releasingWhenNothingWasHeldChangesNothing() {
    var stretch = AwakeStretch()
    stretch.record(holding: false, at: sevenPM)
    #expect(stretch == AwakeStretch())
}

@Test func aClockThatJumpsBackwardsEndsTheStretchWhereItStarted() {
    var stretch = AwakeStretch()
    stretch.record(holding: true, at: sevenPM)
    stretch.record(holding: false, at: sevenPM.addingTimeInterval(-30))
    #expect(stretch.lastStretch == DateInterval(start: sevenPM, duration: 0))
}

@Test func awakeTimeReadsInWholeHoursAndMinutes() {
    #expect(AwakeStretch.format(0) == "<1m")
    #expect(AwakeStretch.format(59) == "<1m")
    #expect(AwakeStretch.format(60) == "1m")
    #expect(AwakeStretch.format(12 * 60 + 59) == "12m")
    #expect(AwakeStretch.format(3_600) == "1h 0m")
    #expect(AwakeStretch.format(5_160) == "1h 26m")
    #expect(AwakeStretch.format(25 * 3_600 + 180) == "25h 3m")
    #expect(AwakeStretch.format(-30) == "<1m")
}
