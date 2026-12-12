import CoreGraphics
import Foundation
import Testing
@testable import LetItBrewAppCore

private let menu = CGSize(width: 380, height: 533)
private let islandSize = CGSize(width: 560, height: 455)
private let islandOrigin = CGPoint(x: 32, y: 42)
private let islandContent = CGSize(width: 496, height: 455 - 42 - 16)

@Test func theCardSitsUnderItsButtonAsInTheHoverMockup() {
    let button = CGRect(x: 146, y: 314, width: 68, height: 30)
    let placement = SessionCardPlacement(
        button: button, surface: .menu, contentSize: menu, height: 56, prefersAbove: false
    )

    #expect(placement.frame == CGRect(x: 10, y: 354, width: 360, height: 56))
    #expect(placement.frame.minX + placement.pointerX == 180)
    #expect(!placement.isAbove)
}

@Test func theCardGoesAboveWhenMoreButtonsFollowOrTheBottomIsNear() {
    let button = CGRect(x: 146, y: 278, width: 68, height: 30)
    let above = SessionCardPlacement(
        button: button, surface: .menu, contentSize: menu, height: 56, prefersAbove: true
    )
    #expect(above.isAbove)
    #expect(above.frame.minY == 212)

    let low = SessionCardPlacement(
        button: button.offsetBy(dx: 0, dy: 180), surface: .menu, contentSize: menu, height: 56,
        prefersAbove: false
    )
    #expect(low.isAbove)
}

@Test func theCardStaysBelowWhenTheCameraIsInTheWay() {
    let placement = SessionCardPlacement(
        button: CGRect(x: 366, y: 90, width: 68, height: 30).offsetBy(dx: -islandOrigin.x, dy: -islandOrigin.y),
        surface: .notch, contentSize: islandContent, height: 56, prefersAbove: true
    )
    #expect(!placement.isAbove)
    #expect(placement.frame.minY + islandOrigin.y == 130)
}

@Test(arguments: [(450.0, 200.0, 284.0), (40, 32, 42), (240, 110, 164), (36, 32, 38)])
func theNotchCardFollowsItsButtonInsideTheIsland(buttonX: CGFloat, cardX: CGFloat, pointerX: CGFloat) {
    let placement = SessionCardPlacement(
        button: CGRect(x: buttonX, y: 150, width: 68, height: 30).offsetBy(dx: -islandOrigin.x, dy: -islandOrigin.y),
        surface: .notch, contentSize: islandContent, height: 56, prefersAbove: false
    )
    #expect(placement.frame.width == 328)
    #expect(placement.frame.minX + islandOrigin.x == cardX)
    #expect(placement.pointerX == pointerX)
}

@Test func theNotchCardGoesAboveAButtonNearTheBottomOfTheIsland() {
    func placement(buttonBottom: CGFloat) -> SessionCardPlacement {
        SessionCardPlacement(
            button: CGRect(x: 300, y: buttonBottom - 30 - islandOrigin.y, width: 68, height: 30),
            surface: .notch, contentSize: islandContent, height: 56, prefersAbove: false
        )
    }
    let lastBottomWithRoom = islandSize.height - 10 - 56 - 10
    #expect(!placement(buttonBottom: lastBottomWithRoom).isAbove)
    #expect(placement(buttonBottom: lastBottomWithRoom + 1).isAbove)
}

@Test func thePointerStaysClearOfTheCardCorners() {
    let placement = SessionCardPlacement(
        button: CGRect(x: 0, y: 150, width: 20, height: 30), surface: .menu, contentSize: menu, height: 56, prefersAbove: false
    )
    #expect(placement.pointerX == 16)
}

@Test func movingTowardsTheCardDelaysANeighbouringButton() {
    let card = CGRect(x: 10, y: 354, width: 360, height: 56)
    let start = CGPoint(x: 180, y: 329)

    #expect(SessionHoverPolicy.delay(from: start, to: CGPoint(x: 230, y: 342), card: card) == 0.25)
    #expect(SessionHoverPolicy.delay(from: start, to: CGPoint(x: 254, y: 330), card: card) == 0.14)
    #expect(SessionHoverPolicy.delay(from: start, to: CGPoint(x: 180, y: 300), card: card) == 0.14)
    #expect(SessionHoverPolicy.delay(from: nil, to: start, card: nil) == 0.14)
}

@Test func movingTowardsACardAboveDelaysTooButNotAwayFromIt() {
    let card = CGRect(x: 10, y: 212, width: 360, height: 56)
    let start = CGPoint(x: 180, y: 293)

    #expect(SessionHoverPolicy.delay(from: start, to: CGPoint(x: 230, y: 280), card: card) == 0.25)
    #expect(SessionHoverPolicy.delay(from: start, to: CGPoint(x: 180, y: 329), card: card) == 0.14)
}

@Test func activationUsesTheLatestProcessAndRejectsAReplacedOne() {
    func session(pid: Int32?, tool: String = "codex") -> MenuSessionPresentation {
        MenuSessionPresentationPolicy.rows(from: [SessionMenuInput(
            id: "a", tool: tool, project: "app", repositoryPath: "/work/app", state: .working,
            activeWorkingTime: 60, updatedAt: Date(timeIntervalSince1970: 0), agentPID: pid
        )], now: Date(timeIntervalSince1970: 0))[0]
    }
    let pressed = session(pid: 41)

    #expect(SessionActivationPolicy.agentPID(for: pressed, in: [session(pid: 41)]) == 41)
    #expect(SessionActivationPolicy.agentPID(for: pressed, in: [session(pid: 42)]) == nil)
    #expect(SessionActivationPolicy.agentPID(for: pressed, in: [session(pid: 41, tool: "claude")]) == nil)
    #expect(SessionActivationPolicy.agentPID(for: pressed, in: []) == nil)
    #expect(SessionActivationPolicy.agentPID(for: session(pid: nil), in: [session(pid: nil)]) == nil)
}
