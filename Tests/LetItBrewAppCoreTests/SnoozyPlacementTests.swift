import Testing
@testable import LetItBrewAppCore

private struct PlacementCase: CustomTestStringConvertible, Sendable {
    let home: SnoozyHome
    let hasNotch: Bool
    let builtInIsOnAndMain: Bool
    let expected: SnoozyPlacement

    var testDescription: String {
        "\(home), notch \(hasNotch), built-in on and main \(builtInIsOnAndMain) → \(expected)"
    }
}

private let placementTable: [PlacementCase] = [
    .init(home: .menuBar, hasNotch: false, builtInIsOnAndMain: false, expected: .menuBar),
    .init(home: .menuBar, hasNotch: false, builtInIsOnAndMain: true, expected: .menuBar),
    .init(home: .menuBar, hasNotch: true, builtInIsOnAndMain: false, expected: .menuBar),
    .init(home: .menuBar, hasNotch: true, builtInIsOnAndMain: true, expected: .menuBar),
    .init(home: .notch, hasNotch: false, builtInIsOnAndMain: false, expected: .menuBar),
    .init(home: .notch, hasNotch: false, builtInIsOnAndMain: true, expected: .menuBar),
    .init(home: .notch, hasNotch: true, builtInIsOnAndMain: false, expected: .menuBar),
    .init(home: .notch, hasNotch: true, builtInIsOnAndMain: true, expected: .notch),
]

@Test(arguments: placementTable)
private func snoozySitsWhereTheSettingAndTheBuiltInDisplayAllow(_ row: PlacementCase) {
    #expect(SnoozyPlacement.resolve(
        home: row.home,
        builtInHasNotch: row.hasNotch,
        builtInIsOnAndMain: row.builtInIsOnAndMain
    ) == row.expected)
}

@Test func withNoChoiceSnoozyLivesInTheNotchOnAMacThatHasOne() {
    #expect(SnoozyHome(storedValue: nil, macHasNotch: true) == .notch)
    #expect(SnoozyHome(storedValue: "somewhere", macHasNotch: true) == .notch)
}

@Test func withNoChoiceSnoozyLivesInTheMenuBarOnAMacWithoutANotch() {
    #expect(SnoozyHome(storedValue: nil, macHasNotch: false) == .menuBar)
    #expect(SnoozyHome(storedValue: "somewhere", macHasNotch: false) == .menuBar)
}

@Test func anExplicitChoiceAlwaysWins() {
    #expect(SnoozyHome(storedValue: SnoozyHome.menuBar.rawValue, macHasNotch: true) == .menuBar)
    #expect(SnoozyHome(storedValue: SnoozyHome.notch.rawValue, macHasNotch: false) == .notch)
}
