import CoreGraphics
import Testing
@testable import LetItBrewAppCore

private let card = CGRect(x: 10, y: 350, width: 360, height: 56)
private let point = CGPoint(x: 180, y: 340)

private func hovering(_ id: String) -> SessionCardState {
    var state = SessionCardState()
    state.pointerMoved(over: id, at: point)
    state.timerFired()
    state.cardFrame = card
    return state
}

@Test func theCardOpensAfterTheHoverDelay() {
    var state = SessionCardState()
    state.pointerMoved(over: "a", at: point)

    #expect(state.selectedID == nil)
    #expect(state.timer == SessionCardTimer(step: .show("a", from: point), delay: 0.14))

    state.timerFired()
    #expect(state.selectedID == "a")
    #expect(state.timer == nil)
}

@Test func leavingBeforeTheDelayOpensNothing() {
    var state = SessionCardState()
    state.pointerMoved(over: "a", at: point)
    state.pointerLeft("a")

    #expect(state.timer == nil)
    #expect(state.selectedID == nil)
}

@Test func theCardStaysWhileThePointerCrossesToIt() {
    var state = hovering("a")
    state.pointerLeft("a")
    #expect(state.timer == SessionCardTimer(step: .hide, delay: 0.15))

    state.pointerOnCard(true)
    #expect(state.timer == nil)
    #expect(state.selectedID == "a")

    state.pointerOnCard(false)
    state.timerFired()
    #expect(state.selectedID == nil)
}

@Test func aButtonCrossedOnTheWayToTheCardWaitsLongerAndIsForgottenOnTheCard() {
    var state = hovering("a")
    state.pointerLeft("a")
    state.pointerMoved(over: "b", at: CGPoint(x: 220, y: 345))
    #expect(state.timer?.delay == 0.25)

    state.pointerOnCard(true)
    #expect(state.timer == nil)
    #expect(state.selectedID == "a")
}

@Test func aButtonUnderTheCardDoesNotTakeOver() {
    var state = hovering("a")
    state.pointerOnCard(true)
    state.pointerMoved(over: "b", at: CGPoint(x: 300, y: 380))

    #expect(state.timer == nil)
    #expect(state.selectedID == "a")
}

@Test func keyboardFocusOpensTheCardAtOnceAndOutranksThePointer() {
    var state = SessionCardState()
    state.focusChanged(to: .open("a"), showsCard: true)
    #expect(state.selectedID == "a")
    #expect(state.isInUseFromKeyboard)

    state.pointerMoved(over: "b", at: point)
    state.pointerLeft("b")
    #expect(state.timer == nil)
    #expect(state.selectedID == "a")

    state.focusChanged(to: .stopTracking("a"), showsCard: true)
    #expect(state.selectedID == "a")

    state.focusChanged(to: nil, showsCard: false)
    #expect(state.selectedID == nil)
}

@Test func escapeClosesTheCardUntilTheNextDeliberateFocus() {
    var state = SessionCardState()
    state.focusChanged(to: .stopTracking("a"), showsCard: true)

    #expect(state.escape() == "a")
    #expect(state.selectedID == nil)
    #expect(state.escape() == nil)

    state.focusChanged(to: .open("a"), showsCard: true)
    #expect(state.selectedID == nil)
    state.focusChanged(to: .open("b"), showsCard: true)
    state.focusChanged(to: .open("a"), showsCard: true)
    #expect(state.selectedID == "a")
}

@Test func escapeKeepsTheCardClosedUntilThePointerComesBack() {
    var state = hovering("a")
    #expect(state.escape() == "a")

    state.pointerMoved(over: "a", at: point)
    #expect(state.timer == nil)

    state.pointerLeft("a")
    state.pointerMoved(over: "a", at: point)
    state.timerFired()
    #expect(state.selectedID == "a")
}

@Test func aPressOutsideClosesTheCardButAPressOnItOrItsButtonDoesNot() {
    var state = hovering("a")
    state.pointerPressed()
    #expect(state.selectedID == "a")

    state.pointerLeft("a")
    state.pointerOnCard(true)
    state.pointerPressed()
    #expect(state.selectedID == "a")

    state.pointerOnCard(false)
    state.pointerPressed()
    #expect(state.selectedID == nil)
    #expect(state.timer == nil)
}

@Test func aSessionThatEndsTakesItsCardAndPendingHoverWithIt() {
    var selected = hovering("a")
    selected.sessionsChanged { $0 != "a" }
    #expect(selected.selectedID == nil)

    var pending = SessionCardState()
    pending.pointerMoved(over: "a", at: point)
    pending.sessionsChanged { $0 != "a" }
    #expect(pending.timer == nil)

    var other = hovering("a")
    other.sessionsChanged { $0 == "a" }
    #expect(other.selectedID == "a")
}

@Test func openingDetailsWithoutThePointerHoldsTheCardOpen() {
    var state = SessionCardState()
    state.showDetails("a")
    #expect(state.isInUseFromKeyboard)

    var clicked = hovering("a")
    clicked.showDetails("a")
    #expect(!clicked.isInUseFromKeyboard)
}
