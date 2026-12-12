import CoreGraphics
import Foundation

public enum MenuFocus: Hashable, Sendable {
    case open(String)
    case stopTracking(String)
    case settings

    public var sessionID: String? {
        switch self {
        case .open(let id), .stopTracking(let id): id
        case .settings: nil
        }
    }
}

public struct SessionCardTimer: Equatable, Sendable {
    public enum Step: Equatable, Sendable {
        case show(String, from: CGPoint)
        case hide
    }

    public let step: Step
    public let delay: TimeInterval
}

public struct SessionCardState: Equatable, Sendable {
    public private(set) var selectedID: String?
    public private(set) var timer: SessionCardTimer?
    public var cardFrame: CGRect?

    private var isHeldByKeyboard = false
    private var pointerIsOnCard = false
    private var hoveredID: String?
    private var suppressedHoverID: String?
    private var suppressedFocus: MenuFocus?
    private var sourcePoint: CGPoint?

    public init() {}

    public var isInUseFromKeyboard: Bool { selectedID != nil && isHeldByKeyboard }

    public mutating func pointerMoved(over id: String, at point: CGPoint) {
        guard !pointerIsOnCard else { return }
        hoveredID = id
        if id == selectedID {
            sourcePoint = point
            timer = nil
            return
        }
        guard !isHeldByKeyboard, id != suppressedHoverID else { return }
        if case .show(id, _) = timer?.step { return }
        timer = SessionCardTimer(
            step: .show(id, from: point),
            delay: SessionHoverPolicy.delay(from: sourcePoint, to: point, card: cardFrame)
        )
    }

    public mutating func pointerLeft(_ id: String) {
        if hoveredID == id { hoveredID = nil }
        if suppressedHoverID == id { suppressedHoverID = nil }
        if !pointerIsOnCard { hideSoon() }
    }

    public mutating func pointerOnCard(_ isOnCard: Bool) {
        pointerIsOnCard = isOnCard
        if isOnCard {
            timer = nil
        } else {
            hideSoon()
        }
    }

    public mutating func pointerPressed() {
        if !pointerIsOnCard, hoveredID != selectedID { dismiss() }
    }

    public mutating func timerFired() {
        guard let step = timer?.step else { return }
        switch step {
        case .show(let id, let point):
            timer = nil
            sourcePoint = point
            selectedID = id
        case .hide:
            dismiss()
        }
    }

    public mutating func focusChanged(to focus: MenuFocus?, showsCard: Bool) {
        guard focus == nil || focus != suppressedFocus else { return }
        suppressedFocus = nil
        if showsCard, let id = focus?.sessionID {
            show(id, fromKeyboard: true)
        } else if isHeldByKeyboard {
            dismiss()
        }
    }

    public mutating func showDetails(_ id: String) {
        show(id, fromKeyboard: isHeldByKeyboard || hoveredID != id)
    }

    public mutating func escape() -> String? {
        guard let id = selectedID else { return nil }
        suppressedHoverID = hoveredID
        suppressedFocus = .open(id)
        dismiss()
        return id
    }

    public mutating func sessionsChanged(isPresent: (String) -> Bool) {
        if let id = hoveredID, !isPresent(id) { hoveredID = nil }
        if case .show(let id, _) = timer?.step, !isPresent(id) { timer = nil }
        if let id = selectedID, !isPresent(id) { dismiss() }
    }

    public mutating func dismiss() {
        selectedID = nil
        timer = nil
        cardFrame = nil
        isHeldByKeyboard = false
        pointerIsOnCard = false
        sourcePoint = nil
    }

    private mutating func show(_ id: String, fromKeyboard: Bool) {
        timer = nil
        suppressedHoverID = nil
        isHeldByKeyboard = fromKeyboard
        selectedID = id
    }

    private mutating func hideSoon() {
        guard !isHeldByKeyboard else { return }
        timer = selectedID == nil ? nil : SessionCardTimer(step: .hide, delay: SessionHoverPolicy.exitDelay)
    }
}

enum SessionHoverPolicy {
    static let openDelay: TimeInterval = 0.14
    static let exitDelay: TimeInterval = 0.15
    private static let crossingDelay: TimeInterval = 0.25

    static func delay(from source: CGPoint?, to point: CGPoint, card: CGRect?) -> TimeInterval {
        guard let source, let card else { return openDelay }
        let edge = card.midY > source.y ? card.minY : card.maxY
        guard edge != source.y else { return openDelay }
        let progress = (point.y - source.y) / (edge - source.y)
        guard progress > 0, progress <= 1 else { return openDelay }
        let left = source.x + (card.minX - source.x) * progress
        let right = source.x + (card.maxX - source.x) * progress
        return left <= point.x && point.x <= right ? crossingDelay : openDelay
    }
}
