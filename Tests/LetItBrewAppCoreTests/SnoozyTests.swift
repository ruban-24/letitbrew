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
private let side = 36

private func render(
    _ look: SnoozyLook,
    _ mood: SnoozyMood,
    frame: Int = 0,
    style: SnoozyStyle = .template(ink: ink, dot: orange),
    margin: Int = 0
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
        look.draw(in: context, mood: mood, frame: frame, scale: CGFloat(side) / SnoozyLook.canvas, style: style)
    }
    return pixels
}

private func inkedPixels(_ pixels: [UInt8]) -> Int {
    stride(from: 3, to: pixels.count, by: 4).count { pixels[$0] > 0 }
}

private func hasOrange(_ pixels: [UInt8]) -> Bool {
    stride(from: 0, to: pixels.count, by: 4).contains { (index: Int) -> Bool in
        let opaque: Bool = pixels[index + 3] == 255
        let red: UInt8 = pixels[index]
        let green: UInt8 = pixels[index + 1]
        let blue: UInt8 = pixels[index + 2]
        let redHigh: Bool = red > 200
        let greenMid: Bool = green > 80 && green < 180
        let blueLow: Bool = blue < 60
        return opaque && redHigh && greenMid && blueLow
    }
}

private func eyeInk(_ pixels: [UInt8]) -> Int {
    let unit = CGFloat(side) / 24
    var total = 0
    for y in Int(10 * unit)..<Int(15.5 * unit) {
        for x in Int(7.5 * unit)..<Int(16.5 * unit) { total += Int(pixels[(y * side + x) * 4 + 3]) }
    }
    return total
}

private func awakeFrames(_ look: SnoozyLook) -> [[UInt8]] {
    let count = look.frameCount(for: .awake, reduceMotion: false, lowPowerMode: false)
    return (0..<count).map { render(look, .awake, frame: $0) }
}

@Test(arguments: SnoozyLook.allCases)
func eachMoodLooksDifferentAndNoAwakeFrameLooksLikeAStillMood(look: SnoozyLook) {
    let still = [render(look, .asleep), render(look, .needsYou), render(look, .paused)]
    #expect(Set(still).count == 3)
    for (index, frame) in awakeFrames(look).enumerated() {
        #expect(!still.contains(frame), "awake frame \(index) matches a still mood")
    }
}

@Test(arguments: SnoozyLook.allCases)
func theAwakeLoopBobsAndBlinks(look: SnoozyLook) {
    let frames = awakeFrames(look)
    #expect(Set(frames).count > 2)
    let open = eyeInk(frames[0])
    #expect(frames.contains { eyeInk($0) < open / 2 }, "no frame closes the eyes")
}

@Test(arguments: SnoozyLook.allCases)
func theAwakeLoopRepeats(look: SnoozyLook) {
    let count = look.frameCount(for: .awake, reduceMotion: false, lowPowerMode: false)
    #expect(count > 1)
    #expect(SnoozyLook.frame(after: count - 1, count: count) == 0)
    #expect(SnoozyLook.frame(after: 0, count: count) == 1)
    #expect(render(look, .awake, frame: count) == render(look, .awake, frame: 0))
}

@Test(arguments: SnoozyLook.allCases)
func reduceMotionOrLowPowerModeHoldsAwakeStillWithItsEyesOpen(look: SnoozyLook) {
    #expect(look.frameCount(for: .awake, reduceMotion: true, lowPowerMode: false) == 1)
    #expect(look.frameCount(for: .awake, reduceMotion: false, lowPowerMode: true) == 1)
    #expect(look.frameCount(for: .awake, reduceMotion: true, lowPowerMode: true) == 1)
    #expect(SnoozyLook.frame(after: 0, count: 1) == 0)
    let still = eyeInk(render(look, .awake, frame: 0))
    let widestOpen = awakeFrames(look).map(eyeInk).max() ?? 0
    #expect(still * 10 >= widestOpen * 9, "the still frame is mid-blink")
}

@Test(arguments: SnoozyLook.allCases)
func onlyAwakeAnimates(look: SnoozyLook) {
    for mood in [SnoozyMood.asleep, .needsYou, .paused] {
        #expect(look.frameCount(for: mood, reduceMotion: false, lowPowerMode: false) == 1)
    }
}

@Test(arguments: SnoozyLook.allCases)
func everyMoodDrawsAVisibleMostlyTransparentGlyph(look: SnoozyLook) {
    let total = side * side
    for mood in SnoozyMood.allCases {
        let inked = inkedPixels(render(look, mood))
        #expect(inked * 100 / total > 10, "\(mood) is nearly blank")
        #expect(inked * 100 / total < 60, "\(mood) would render as a solid square")
    }
}

@Test(arguments: SnoozyLook.allCases)
func onlyNeedsYouShowsTheOrangeDot(look: SnoozyLook) {
    #expect(hasOrange(render(look, .needsYou)))
    #expect(!hasOrange(render(look, .asleep)))
    #expect(!hasOrange(render(look, .paused)))
    for frame in awakeFrames(look) { #expect(!hasOrange(frame)) }
}

@Test(arguments: SnoozyLook.allCases)
func pausedTurnsTheScreenOffSoNoEyesShowInIt(look: SnoozyLook) {
    func screenInk(_ pixels: [UInt8]) -> Int {
        let y = Int(12.4 * CGFloat(side) / 24)
        return (Int(8 * CGFloat(side) / 24)..<Int(11 * CGFloat(side) / 24)).count { x in
            pixels[(y * side + x) * 4 + 3] > 0
        }
    }
    #expect(screenInk(render(look, .paused)) == 0)
    #expect(screenInk(render(look, .needsYou)) > 0)
    #expect(screenInk(render(look, .awake)) > 0)
}

@Test(arguments: SnoozyLook.allCases)
func everyFrameOfEveryMoodFitsInsideItsCanvas(look: SnoozyLook) {
    let margin = side
    let bitmap = side * 3
    for style in [SnoozyStyle.template(ink: ink, dot: orange), .colour(dot: orange)] {
        for mood in SnoozyMood.allCases {
            for frame in 0..<look.frameCount(for: mood, reduceMotion: false, lowPowerMode: false) {
                let pixels = render(look, mood, frame: frame, style: style, margin: margin)
                var outside = 0
                for y in 0..<bitmap {
                    for x in 0..<bitmap where pixels[(y * bitmap + x) * 4 + 3] > 0 {
                        if !(margin..<margin + side).contains(x) || !(margin..<margin + side).contains(y) { outside += 1 }
                    }
                }
                #expect(outside == 0, "\(mood) frame \(frame)")
            }
        }
    }
}

@Test(arguments: SnoozyLook.allCases)
func theColourPreviewIsInColourAndDiffersFromTheTemplate(look: SnoozyLook) {
    let colour = render(look, .awake, style: .colour(dot: orange))
    #expect(colour != render(look, .awake))
    let tinted = stride(from: 0, to: colour.count, by: 4).contains { (index: Int) -> Bool in
        let opaque: Bool = colour[index + 3] == 255
        let channels: Set<UInt8> = [colour[index], colour[index + 1], colour[index + 2]]
        return opaque && channels.count > 1
    }
    #expect(tinted)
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
