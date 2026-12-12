import CoreGraphics
import Foundation

public struct SessionCardPlacement: Equatable, Sendable {
    public static let height: CGFloat = 56
    public static let extraLineHeight: CGFloat = 17
    private static let clearance: CGFloat = 10
    private static let pointerInset: CGFloat = 16

    public let frame: CGRect
    public let pointerX: CGFloat
    public let isAbove: Bool

    public static func width(on surface: MenuSurface) -> CGFloat {
        surface == .notch ? 328 : 360
    }

    public init(
        button: CGRect,
        surface: MenuSurface,
        contentSize: CGSize,
        height: CGFloat,
        prefersAbove: Bool
    ) {
        let width = Self.width(on: surface)
        let margin: CGFloat = surface == .notch ? 0 : 10
        let x = min(max(button.midX - width / 2, margin), contentSize.width - margin - width)
        let highest: CGFloat = surface == .notch ? 0 : Self.clearance
        let bottomPadding = surface == .notch ? MenuBoardMetrics.notchBottomPadding : 0
        let lowest = contentSize.height + bottomPadding - Self.clearance - height
        let below = button.maxY + Self.clearance
        let above = button.minY - Self.clearance - height
        isAbove = prefersAbove ? above >= highest : below > lowest
        frame = CGRect(x: x, y: max(highest, min(isAbove ? above : below, lowest)), width: width, height: height)
        pointerX = min(max(button.midX - x, Self.pointerInset), width - Self.pointerInset)
    }
}
