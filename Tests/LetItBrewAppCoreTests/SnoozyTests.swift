import CoreGraphics
import Foundation
import Testing
@testable import LetItBrewAppCore

@Test func pausedBeatsAWaitingAgentWhichBeatsKeepingAwake() {
    #expect(SnoozyMood.resolve(isPaused: true, isKeepingAwake: true, isWaitingForYou: true) == .paused)
    #expect(SnoozyMood.resolve(isPaused: false, isKeepingAwake: true, isWaitingForYou: true) == .needsYou)
    #expect(SnoozyMood.resolve(isPaused: false, isKeepingAwake: false, isWaitingForYou: true) == .needsYou)
    #expect(SnoozyMood.resolve(isPaused: false, isKeepingAwake: true, isWaitingForYou: false) == .awake)
    #expect(SnoozyMood.resolve(isPaused: false, isKeepingAwake: false, isWaitingForYou: false) == .asleep)
}

@Test func thePickerOffersTheFourLooksInOrderWithTheirNames() {
    #expect(SnoozyLook.allCases.map(\.displayName) == ["Nightcap", "TV-head", "Cat-bot", "Bear-bot"])
}

private let ink = CGColor(red: 0, green: 0, blue: 0, alpha: 1)
private let orange = CGColor(red: 1, green: 0.5, blue: 0, alpha: 1)
private let side = 96
private let unit = CGFloat(side) / 24

private struct Face: Hashable {
    let pixels: [UInt8]
    let dx: CGFloat
}

private func nightcapShift(_ look: SnoozyLook) -> CGFloat {
    look == .nightcap ? -0.4 : 0
}

private func render(
    _ look: SnoozyLook,
    _ mood: SnoozyMood,
    blinking: Bool = false,
    style: SnoozyStyle = SnoozyStyle(ink: ink)
) -> Face {
    Face(pixels: render(look, mood, blinking: blinking, style: style, margin: 0), dx: nightcapShift(look))
}

private func render(
    _ look: SnoozyLook,
    _ mood: SnoozyMood,
    blinking: Bool = false,
    style: SnoozyStyle = SnoozyStyle(ink: ink),
    margin: Int
) -> [UInt8] {
    let bitmap = side + margin * 2
    var pixels = [UInt8](repeating: 0, count: bitmap * bitmap * 4)
    pixels.withUnsafeMutableBytes { buffer in
        let context = CGContext(
            data: buffer.baseAddress,
            width: bitmap,
            height: bitmap,
            bitsPerComponent: 8,
            bytesPerRow: bitmap * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        context.translateBy(x: CGFloat(margin), y: CGFloat(side + margin))
        context.scaleBy(x: 1, y: -1)
        look.draw(
            in: context,
            mood: mood,
            blinking: blinking,
            scale: unit,
            style: style
        )
    }
    return pixels
}

private func index(_ face: Face, _ x: CGFloat, _ y: CGFloat) -> Int {
    (Int(y * unit) * side + Int((x + face.dx) * unit)) * 4
}

private func alpha(_ face: Face, _ x: CGFloat, _ y: CGFloat) -> UInt8 {
    face.pixels[index(face, x, y) + 3]
}

private func isInked(_ face: Face, _ x: CGFloat, _ y: CGFloat) -> Bool {
    alpha(face, x, y) == 255
}

private func isClear(_ face: Face, _ x: CGFloat, _ y: CGFloat) -> Bool {
    alpha(face, x, y) == 0
}

@Test(arguments: SnoozyLook.allCases)
func snoozyIsAFaceOnlyAnOutlinedHeadAroundAClearScreenWithNoBody(look: SnoozyLook) {
    for mood in SnoozyMood.allCases {
        let face = render(look, mood)
        #expect(isInked(face, 2.9, 15), "\(mood) left wall")
        #expect(isInked(face, 21.1, 15), "\(mood) right wall")
        #expect(isInked(face, 12, 21.5), "\(mood) chin")
        #expect(isClear(face, 12, 19.8), "\(mood) screen below the eyes")
        #expect(isClear(face, 12, 23.4), "\(mood) below the head")
        #expect(isClear(face, 1, 15), "\(mood) left of the head")
    }
}

@Test(arguments: SnoozyLook.allCases)
func awakeSnoozyHasTwoBigRoundEyesWithAClearHighlight(look: SnoozyLook) {
    let face = render(look, .awake)
    for centre in [CGFloat(8.85), 15.15] {
        #expect(isInked(face, centre + 0.8, 16.2))
        #expect(isInked(face, centre - 2.5, 15.3))
        #expect(isInked(face, centre + 2.5, 15.3))
        #expect(isClear(face, centre - 1, 14.2), "highlight")
    }
    #expect(isClear(face, 5.2, 15.3))
    #expect(isClear(face, 18.8, 15.3))
}

private struct TopCase: CustomTestStringConvertible, Sendable {
    let look: SnoozyLook
    let inked: [CGPoint]
    let clear: [CGPoint]

    var testDescription: String { look.displayName }
}

private let tops: [TopCase] = [
    .init(
        look: .nightcap,
        inked: [CGPoint(x: 12.2, y: 5), CGPoint(x: 6, y: 6), CGPoint(x: 23.2, y: 6)],
        clear: [CGPoint(x: 8, y: 1.2), CGPoint(x: 1.5, y: 5)]
    ),
    .init(
        look: .tvHead,
        inked: [CGPoint(x: 8, y: 2.8), CGPoint(x: 16, y: 2.8), CGPoint(x: 10.1, y: 5.8), CGPoint(x: 13.9, y: 5.8)],
        clear: [CGPoint(x: 12, y: 4), CGPoint(x: 12.2, y: 5), CGPoint(x: 5.8, y: 5.5)]
    ),
    .init(
        look: .catBot,
        inked: [CGPoint(x: 6.2, y: 5), CGPoint(x: 17.8, y: 5)],
        clear: [CGPoint(x: 12, y: 4), CGPoint(x: 12.2, y: 5), CGPoint(x: 8, y: 2.8)]
    ),
    .init(
        look: .bearBot,
        inked: [CGPoint(x: 5.8, y: 5.5), CGPoint(x: 17, y: 5)],
        clear: [CGPoint(x: 12, y: 4), CGPoint(x: 12.2, y: 5), CGPoint(x: 8, y: 2.8)]
    ),
]

@Test(arguments: tops)
private func eachLookWearsItsOwnTopAboveTheHead(_ top: TopCase) {
    for mood in SnoozyMood.allCases {
        let face = render(top.look, mood)
        for point in top.inked { #expect(isInked(face, point.x, point.y), "\(mood) \(point)") }
        for point in top.clear { #expect(isClear(face, point.x, point.y), "\(mood) \(point)") }
    }
}

private func isOrange(_ pixels: [UInt8], at index: Int) -> Bool {
    pixels[index + 3] == 255 && pixels[index] > 200
        && (80..<180).contains(pixels[index + 1]) && pixels[index + 2] < 60
}

private func isOrange(_ face: Face, _ x: CGFloat, _ y: CGFloat) -> Bool {
    isOrange(face.pixels, at: index(face, x, y))
}

private func hasOrange(_ face: Face) -> Bool {
    stride(from: 0, to: face.pixels.count, by: 4).contains { isOrange(face.pixels, at: $0) }
}

@Test func theNightcapBrimIsAShortSlotWithBothEndsInsideTheRim() {
    let face = render(.nightcap, .awake)
    #expect(isClear(face, 12, 9.2))
    #expect(isClear(face, 7.2, 9.2))
    #expect(isClear(face, 16.6, 9.2))
    #expect(isInked(face, 5.8, 9.2))
    #expect(isInked(face, 18.2, 9.2))
}

@Test(arguments: SnoozyLook.allCases)
func needsYouWidensTheEyesAndFillsADotInACutOutRing(look: SnoozyLook) {
    let face = render(look, .needsYou)
    #expect(isInked(face, 21, 9.2), "dot")
    #expect(isClear(face, 18.5, 9.2), "ring")
    #expect(isClear(face, 21, 11.9), "ring")
    #expect(isInked(render(look, .awake), 18.5, 9.2))
    #expect(isInked(face, 5.76, 15.3))
    #expect(!isInked(render(look, .awake), 5.76, 15.3))
    #expect(isClear(face, 8.85 - 1, 14.2), "highlight")
}

@Test(arguments: SnoozyLook.allCases)
func everyMoodIsOneInkUnlessTheStyleAsksForAColouredDot(look: SnoozyLook) {
    for (mood, blinking) in expressions {
        #expect(!hasOrange(render(look, mood, blinking: blinking)), "\(mood)")
    }
    let alert = SnoozyStyle(ink: ink, dot: orange)
    #expect(isOrange(render(look, .needsYou, style: alert), 21, 9.2))
    for mood in [SnoozyMood.awake, .asleep, .paused] {
        #expect(!hasOrange(render(look, mood, style: alert)), "\(mood)")
    }
}

@Test(arguments: SnoozyLook.allCases)
func pausedSnoozyHasFlatEyesAndASlashCutThroughItsHead(look: SnoozyLook) {
    let face = render(look, .paused)
    let awake = render(look, .awake)
    #expect(isInked(face, 15.15, 15.3), "right eye dash")
    #expect(isInked(face, 7.2, 15.3), "left eye dash")
    #expect(isClear(face, 15.15, 14.2), "above the right dash")
    #expect(isClear(face, 18.3, 15.3), "past the right dash")
    #expect(isInked(face, 6, 19.66), "slash")
    #expect(isInked(face, 12.3, 13.5), "slash")
    #expect(isClear(face, 17.3, 10.1), "gap beside the slash")
    #expect(isInked(awake, 17.3, 10.1))
}

@Test(arguments: SnoozyLook.allCases)
func asleepSnoozyHasClosedEyesDrawnAsArcs(look: SnoozyLook) {
    let face = render(look, .asleep)
    for centre in [CGFloat(8.85), 15.15] {
        #expect(isInked(face, centre, 16.0), "bottom of the arc")
        #expect(isInked(face, centre, 16.6), "bottom edge of the arc")
        #expect(isInked(face, centre - 2.3, 14.8), "end of the arc")
        #expect(isClear(face, centre, 14.3), "above the arc")
        #expect(isClear(face, centre, 17.3), "below the arc")
    }
}

@Test(arguments: SnoozyLook.allCases)
func aBlinkIsThePausedFaceWithoutItsSlash(look: SnoozyLook) {
    let blink = render(look, .awake, blinking: true)
    let paused = render(look, .paused)
    for centre in [CGFloat(8.85), 15.15] {
        #expect(isInked(blink, centre - 2.7, 15.3), "dash end")
        #expect(isInked(blink, centre + 2.6, 15.3), "dash end")
        #expect(isClear(blink, centre + 0.8, 16.2), "below the dash")
        #expect(isClear(blink, centre, 14.3), "above the dash")
    }
    var differences = 0
    for row in 0..<side {
        for column in 0..<side where distanceFromSlash(column: column, row: row, dx: blink.dx) > 2 {
            let pixel = (row * side + column) * 4 + 3
            if blink.pixels[pixel] != paused.pixels[pixel] { differences += 1 }
        }
    }
    #expect(differences == 0)
    #expect(blink != paused)
}

private func distanceFromSlash(column: Int, row: Int, dx: CGFloat) -> CGFloat {
    let x = (CGFloat(column) + 0.5) / unit - dx
    let y = (CGFloat(row) + 0.5) / unit
    let along = CGVector(dx: 21.6 - 3, dy: 4.4 - 22.6)
    return abs((x - 3) * along.dy - (y - 22.6) * along.dx) / hypot(along.dx, along.dy)
}

@Test(arguments: SnoozyLook.allCases)
func onlyAwakeEyesBlink(look: SnoozyLook) {
    for mood in [SnoozyMood.asleep, .needsYou, .paused] {
        #expect(render(look, mood, blinking: true) == render(look, mood), "\(mood)")
    }
}

@Test(arguments: SnoozyLook.allCases)
func everyExpressionFitsInsideItsCanvas(look: SnoozyLook) {
    let margin = side / 2
    let bitmap = side + margin * 2
    for (mood, blinking) in expressions {
        let pixels = render(look, mood, blinking: blinking, margin: margin)
        var outside = 0
        for y in 0..<bitmap {
            for x in 0..<bitmap where pixels[(y * bitmap + x) * 4 + 3] > 0 {
                if !(margin..<margin + side).contains(x) || !(margin..<margin + side).contains(y) { outside += 1 }
            }
        }
        #expect(outside == 0, "\(mood) blinking \(blinking)")
    }
}

private let expressions: [(SnoozyMood, Bool)] = [
    (.awake, false), (.awake, true), (.needsYou, false), (.paused, false), (.asleep, false),
]

@Test(arguments: SnoozyLook.allCases)
func theFiveExpressionsAreDistinctVisibleAndMostlyTransparent(look: SnoozyLook) {
    let renders = expressions.map { render(look, $0.0, blinking: $0.1) }
    #expect(Set(renders).count == expressions.count)
    for (index, face) in renders.enumerated() {
        let inked = stride(from: 3, to: face.pixels.count, by: 4).count { face.pixels[$0] > 0 }
        #expect(inked * 100 / (side * side) > 15, "\(expressions[index]) is nearly blank")
        #expect(inked * 100 / (side * side) < 60, "\(expressions[index]) is nearly solid")
    }
}

@Test func snoozyBlinksForAnInstantEveryFourToSixSeconds() {
    #expect(SnoozyBlink.duration == .milliseconds(150))
    #expect(SnoozyBlink.wait(fraction: 0) == .seconds(4))
    #expect(SnoozyBlink.wait(fraction: 0.5) == .seconds(5))
    #expect(SnoozyBlink.wait(fraction: 1) == .seconds(6))
}

@Test func onlyAnAwakeSnoozyBlinksAndNeverWithReduceMotionOrLowPowerMode() {
    #expect(SnoozyBlink.isAllowed(mood: .awake, reduceMotion: false, lowPowerMode: false))
    #expect(!SnoozyBlink.isAllowed(mood: .awake, reduceMotion: true, lowPowerMode: false))
    #expect(!SnoozyBlink.isAllowed(mood: .awake, reduceMotion: false, lowPowerMode: true))
    for mood in [SnoozyMood.asleep, .needsYou, .paused] {
        #expect(!SnoozyBlink.isAllowed(mood: mood, reduceMotion: false, lowPowerMode: false))
    }
}

@Test func withNoSavedChoiceOrAnUnknownOneSnoozyIsANightcap() {
    for stored in [nil, "", "flask", "beerMug", "coffee", "kettle", "cauldron", "pint"] {
        #expect(SnoozyLook(storedValue: stored) == .nightcap)
    }
}

@Test(arguments: SnoozyLook.allCases)
func aSavedLookComesBackAfterRelaunch(look: SnoozyLook) {
    #expect(SnoozyLook(storedValue: look.rawValue) == look)
}

private func toolTip(
    _ mood: SnoozyMood,
    working: Int = 0,
    waiting: Int = 0,
    keepingAwake: Bool = false,
    idleReason: String = "Watching for agents"
) -> String {
    MenuBarToolTipCopy.resolve(
        mood: mood,
        workingCount: working,
        waitingCount: waiting,
        isKeepingAwake: keepingAwake,
        idleReason: idleReason
    )
}

@Test func theToolTipDescribesWhatSnoozyIsDoing() {
    #expect(toolTip(.awake, working: 2, keepingAwake: true) == "Keeping awake · 2 agents working")
    #expect(toolTip(.awake, working: 1, keepingAwake: true) == "Keeping awake · 1 agent working")
    #expect(toolTip(.awake, keepingAwake: true) == "Keeping awake")
    #expect(toolTip(.paused, working: 2, waiting: 1) == "Snoozy is paused")
    #expect(toolTip(.needsYou, waiting: 1) == "1 agent needs you")
    #expect(toolTip(.needsYou, working: 1, waiting: 2, keepingAwake: true)
        == "Keeping awake · 2 agents need you")
    #expect(toolTip(.asleep, idleReason: "Low Power Mode is on") == "Low Power Mode is on")
}

@Suite struct SnoozyLookPreferenceTests {
    private let suiteName = "SnoozyLookPreferenceTests.\(UUID().uuidString)"

    private func withDefaults(_ body: (UserDefaults) throws -> Void) rethrows {
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        try body(defaults)
    }

    @Test func aFreshMacStartsWithTheNightcap() {
        withDefaults { defaults in
            #expect(SnoozyLook(defaults: defaults) == .nightcap)
        }
    }

    @Test(arguments: SnoozyLook.allCases)
    func aChosenLookIsStillChosenAfterRelaunch(look: SnoozyLook) {
        withDefaults { defaults in
            look.save(to: defaults)
            let relaunched = UserDefaults(suiteName: suiteName)!
            #expect(SnoozyLook(defaults: relaunched) == look)
        }
    }

    @Test func aLookSavedByAnEarlierBuildIsKept() {
        withDefaults { defaults in
            defaults.set("bearBot", forKey: "snoozyLook")
            #expect(SnoozyLook(defaults: defaults) == .bearBot)
        }
    }
}
