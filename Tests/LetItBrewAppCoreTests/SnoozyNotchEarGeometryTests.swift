import CoreGraphics
import Testing
@testable import LetItBrewAppCore

private let builtIn = CGRect(x: 0, y: 0, width: 1512, height: 982)

@Test func thePanelReachesUnderTheNotchToCoverItsRoundedBottomCorner() throws {
    let geometry = try #require(SnoozyNotchEarGeometry.resolve(
        screenFrame: builtIn,
        topInset: 32,
        auxiliaryTopRightMinX: 848.5
    ))

    #expect(geometry.panelFrame.minX <= 848.5 - SnoozyNotchEarGeometry.notchOverlap)
    #expect(geometry.panelFrame.minX == 836)
    #expect(geometry.panelFrame.maxY == builtIn.maxY)
    #expect(geometry.panelFrame.height == 32)
    #expect(geometry.panelFrame.maxX == 848.5 + 32 + SnoozyNotchEarGeometry.earPadding)
}

@Test func theRobotAndTheMenuStayInTheVisibleEarBesideTheNotch() throws {
    let geometry = try #require(SnoozyNotchEarGeometry.resolve(
        screenFrame: builtIn,
        topInset: 32,
        auxiliaryTopRightMinX: 848.5
    ))

    #expect(geometry.earRect == CGRect(x: 12.5, y: 0, width: 40, height: 32))
    #expect(geometry.panelFrame.minX + geometry.earRect.minX == 848.5)
    #expect(geometry.earRect.maxX == geometry.panelFrame.width)
}

@Test func theOverlapCoversANotchCornerRadius() {
    #expect(SnoozyNotchEarGeometry.notchOverlap >= 10)
}

@Test func aScreenWithoutANotchHasNoEar() {
    #expect(SnoozyNotchEarGeometry.resolve(screenFrame: builtIn, topInset: 0, auxiliaryTopRightMinX: 848.5) == nil)
    #expect(SnoozyNotchEarGeometry.resolve(screenFrame: builtIn, topInset: 32, auxiliaryTopRightMinX: nil) == nil)
}
