import CoreGraphics
import Testing
@testable import LetItBrewAppCore

private let builtIn = CGRect(x: 0, y: 0, width: 1512, height: 982)

@Test func theClosedIslandWrapsTheCameraWithAShoulderOnEachSide() throws {
    let geometry = try #require(SnoozyNotchEarGeometry.resolve(
        screenFrame: builtIn,
        topInset: 32,
        auxiliaryTopLeftMaxX: 663.5,
        auxiliaryTopRightMinX: 848.5
    ))

    #expect(geometry.panelFrame == CGRect(x: 656, y: 950, width: 240, height: 32))
    #expect(geometry.panelFrame.maxY == builtIn.maxY)
    #expect(geometry.islandRect == CGRect(x: 0.5, y: 0, width: 239, height: 32))
}

@Test func theFaceStaysInTheRightWingSeventeenPointsFromTheIslandEdge() throws {
    let geometry = try #require(SnoozyNotchEarGeometry.resolve(
        screenFrame: builtIn,
        topInset: 32,
        auxiliaryTopRightMinX: 848.5
    ))

    let faceMaxX = geometry.earRect.midX + 20 / 2
    #expect(geometry.panelFrame.minX + geometry.earRect.minX == 848.5)
    #expect(geometry.islandRect.maxX - faceMaxX == 17)
    #expect(geometry.earRect.height == 32)
}

@Test(arguments: [
    (CGFloat(24), CGFloat(700.25), CGFloat(811.75)),
    (32, 663.5, 848.5),
    (38, 512, 1000),
    (44, 311.5, 1200.5),
])
func theIslandMeetsTheCameraEdgesWhileThePanelStaysOnWholePoints(
    topInset: CGFloat,
    notchMinX: CGFloat,
    earMinX: CGFloat
) throws {
    let geometry = try #require(SnoozyNotchEarGeometry.resolve(
        screenFrame: builtIn,
        topInset: topInset,
        auxiliaryTopLeftMaxX: notchMinX,
        auxiliaryTopRightMinX: earMinX
    ))

    #expect(geometry.panelFrame.minX + geometry.islandRect.minX + geometry.shoulder == geometry.notchRect.minX)
    #expect(geometry.panelFrame.minX + geometry.earRect.minX == geometry.notchRect.maxX)
    #expect(CGRect(origin: .zero, size: geometry.panelFrame.size).contains(geometry.islandRect))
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
    #expect(geometry.islandRect.maxX - geometry.earRect.maxX == shoulder)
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
