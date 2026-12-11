import CoreGraphics

public struct SnoozyNotchEarGeometry: Equatable, Sendable {
    public static let notchOverlap: CGFloat = 12
    public static let earPadding: CGFloat = 8

    public let panelFrame: CGRect
    public let earRect: CGRect

    public static func resolve(
        screenFrame: CGRect,
        topInset: CGFloat,
        auxiliaryTopRightMinX: CGFloat?
    ) -> SnoozyNotchEarGeometry? {
        guard topInset > 0, let earMinX = auxiliaryTopRightMinX else { return nil }
        let earWidth = topInset + earPadding
        let panelMinX = earMinX.rounded(.down) - notchOverlap
        let earOffset = earMinX - panelMinX
        return SnoozyNotchEarGeometry(
            panelFrame: CGRect(
                x: panelMinX,
                y: screenFrame.maxY - topInset,
                width: earOffset + earWidth,
                height: topInset
            ),
            earRect: CGRect(x: earOffset, y: 0, width: earWidth, height: topInset)
        )
    }
}
