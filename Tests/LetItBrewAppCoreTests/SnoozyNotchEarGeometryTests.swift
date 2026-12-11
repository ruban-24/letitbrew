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

    #expect(geometry.panelFrame == CGRect(x: 832, y: 950, width: 64, height: 32))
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
    #expect(geometry.earRect.maxX == geometry.panelFrame.width - geometry.shoulder)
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

@Test(arguments: [
    (CGFloat(32), CGFloat(7), CGFloat(10)),
    (38, 8, 12),
    (24, 5, 8),
])
func theIslandShoulderAndCornerFollowTheNotchHeight(
    topInset: CGFloat,
    shoulder: CGFloat,
    cornerRadius: CGFloat
) throws {
    let geometry = try #require(SnoozyNotchEarGeometry.resolve(
        screenFrame: builtIn,
        topInset: topInset,
        auxiliaryTopRightMinX: 848.5
    ))

    #expect(geometry.shoulder == shoulder)
    #expect(geometry.cornerRadius == cornerRadius)
    #expect(geometry.panelFrame.width - geometry.earRect.maxX == shoulder)
}

@Test func theNotchSpansTheGapBetweenTheTwoMenuBarAreas() throws {
    let geometry = try #require(SnoozyNotchEarGeometry.resolve(
        screenFrame: builtIn,
        topInset: 32,
        auxiliaryTopLeftMaxX: 663.5,
        auxiliaryTopRightMinX: 848.5
    ))

    #expect(geometry.notchRect == CGRect(x: 663.5, y: 950, width: 185, height: 32))
}

@Test func withoutTheLeftAreaTheNotchIsCentredOnTheScreen() throws {
    let geometry = try #require(SnoozyNotchEarGeometry.resolve(
        screenFrame: CGRect(x: 1512, y: 0, width: 1512, height: 982),
        topInset: 32,
        auxiliaryTopRightMinX: 2360.5
    ))

    #expect(geometry.notchRect == CGRect(x: 2175.5, y: 950, width: 185, height: 32))
}

@Test func theOpenPanelHangsFromTheTopOfTheScreenCentredOnTheNotch() throws {
    let geometry = try #require(SnoozyNotchEarGeometry.resolve(
        screenFrame: builtIn,
        topInset: 32,
        auxiliaryTopLeftMaxX: 663.5,
        auxiliaryTopRightMinX: 848.5
    ))

    #expect(geometry.openFrame(size: CGSize(width: 560, height: 310))
        == CGRect(x: 476, y: 672, width: 560, height: 310))
    #expect(geometry.openFrame(size: CGSize(width: 461, height: 104.4))
        == CGRect(x: 525, y: 877, width: 461, height: 105))
    #expect(geometry.openFrame(size: CGSize(width: 2_000, height: 310)).minX == builtIn.minX)
}
