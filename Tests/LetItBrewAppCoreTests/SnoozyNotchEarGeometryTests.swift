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

    #expect(geometry.panelFrame == CGRect(x: 832, y: 950, width: 57, height: 32))
    #expect(geometry.panelFrame.maxY == builtIn.maxY)
}

@Test func theRobotAndTheMenuStayInTheVisibleEarBesideTheNotch() throws {
    let geometry = try #require(SnoozyNotchEarGeometry.resolve(
        screenFrame: builtIn,
        topInset: 32,
        auxiliaryTopRightMinX: 848.5
    ))

    #expect(geometry.panelFrame.minX + geometry.earRect.minX == 848.5)
    #expect(geometry.earRect.width >= 32 + SnoozyNotchEarGeometry.earPadding)
    #expect(geometry.earRect.maxX == geometry.panelFrame.width)
    #expect(geometry.earRect.height == 32)
}

@Test(arguments: [
    (CGFloat(24), CGFloat(700.25)),
    (32, 848.5),
    (38, 1000),
    (44, 1200.5),
])
func theOverlapGrowsWithTheNotchAndThePanelStaysOnWholePoints(
    topInset: CGFloat,
    earMinX: CGFloat
) throws {
    let geometry = try #require(SnoozyNotchEarGeometry.resolve(
        screenFrame: builtIn,
        topInset: topInset,
        auxiliaryTopRightMinX: earMinX
    ))

    #expect(earMinX - geometry.panelFrame.minX >= max(SnoozyNotchEarGeometry.minimumNotchOverlap, topInset / 2))
    #expect(geometry.panelFrame.minX == geometry.panelFrame.minX.rounded())
    #expect(geometry.panelFrame.width == geometry.panelFrame.width.rounded())
    #expect(geometry.panelFrame.height == topInset)
}

@Test func aScreenWithoutANotchHasNoEar() {
    #expect(SnoozyNotchEarGeometry.resolve(screenFrame: builtIn, topInset: 0, auxiliaryTopRightMinX: 848.5) == nil)
    #expect(SnoozyNotchEarGeometry.resolve(screenFrame: builtIn, topInset: 32, auxiliaryTopRightMinX: nil) == nil)
}
