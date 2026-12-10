import Testing
@testable import LetItBrewAppCore

private struct PlacementCase: CustomTestStringConvertible, Sendable {
    let home: SnoozyHome
    let hasNotch: Bool
    let builtInIsOnAndMain: Bool
    let fullScreen: Bool
    let expected: SnoozyPlacement

    var testDescription: String {
        "\(home), notch \(hasNotch), built-in on and main \(builtInIsOnAndMain), full screen \(fullScreen) → \(expected)"
    }
}

private let placementTable: [PlacementCase] = [
    .init(home: .menuBar, hasNotch: false, builtInIsOnAndMain: false, fullScreen: false, expected: .menuBar),
    .init(home: .menuBar, hasNotch: false, builtInIsOnAndMain: false, fullScreen: true, expected: .menuBar),
    .init(home: .menuBar, hasNotch: false, builtInIsOnAndMain: true, fullScreen: false, expected: .menuBar),
    .init(home: .menuBar, hasNotch: false, builtInIsOnAndMain: true, fullScreen: true, expected: .menuBar),
    .init(home: .menuBar, hasNotch: true, builtInIsOnAndMain: false, fullScreen: false, expected: .menuBar),
    .init(home: .menuBar, hasNotch: true, builtInIsOnAndMain: false, fullScreen: true, expected: .menuBar),
    .init(home: .menuBar, hasNotch: true, builtInIsOnAndMain: true, fullScreen: false, expected: .menuBar),
    .init(home: .menuBar, hasNotch: true, builtInIsOnAndMain: true, fullScreen: true, expected: .menuBar),
    .init(home: .notch, hasNotch: false, builtInIsOnAndMain: false, fullScreen: false, expected: .menuBar),
    .init(home: .notch, hasNotch: false, builtInIsOnAndMain: false, fullScreen: true, expected: .menuBar),
    .init(home: .notch, hasNotch: false, builtInIsOnAndMain: true, fullScreen: false, expected: .menuBar),
    .init(home: .notch, hasNotch: false, builtInIsOnAndMain: true, fullScreen: true, expected: .menuBar),
    .init(home: .notch, hasNotch: true, builtInIsOnAndMain: false, fullScreen: false, expected: .menuBar),
    .init(home: .notch, hasNotch: true, builtInIsOnAndMain: false, fullScreen: true, expected: .menuBar),
    .init(home: .notch, hasNotch: true, builtInIsOnAndMain: true, fullScreen: false, expected: .notch),
    .init(home: .notch, hasNotch: true, builtInIsOnAndMain: true, fullScreen: true, expected: .hidden),
]

@Test(arguments: placementTable)
private func snoozySitsWhereTheSettingAndTheBuiltInDisplayAllow(_ row: PlacementCase) {
    #expect(SnoozyPlacement.resolve(
        home: row.home,
        builtInHasNotch: row.hasNotch,
        builtInIsOnAndMain: row.builtInIsOnAndMain,
        activeSpaceIsFullScreen: row.fullScreen
    ) == row.expected)
}

@Test func snoozyLivesInTheMenuBarUntilTheNotchIsChosen() {
    #expect(SnoozyHome(storedValue: nil) == .menuBar)
    #expect(SnoozyHome(storedValue: "somewhere") == .menuBar)
    #expect(SnoozyHome(storedValue: SnoozyHome.notch.rawValue) == .notch)
}
