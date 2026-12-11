import CoreGraphics

public struct SnoozyNotchEarGeometry: Equatable, Sendable {
    public static let minimumNotchOverlap: CGFloat = 12
    public static let earPadding: CGFloat = 8

    public let panelFrame: CGRect
    public let earRect: CGRect

    public static func resolve(
        screenFrame: CGRect,
        topInset: CGFloat,
        auxiliaryTopRightMinX: CGFloat?
    ) -> SnoozyNotchEarGeometry? {
        guard topInset > 0, let earMinX = auxiliaryTopRightMinX else { return nil }
        let overlap = max(minimumNotchOverlap, (topInset / 2).rounded(.up))
        let panelMinX = earMinX.rounded(.down) - overlap
        let earOffset = earMinX - panelMinX
        let panelWidth = (earOffset + topInset + earPadding).rounded(.up)
        return SnoozyNotchEarGeometry(
            panelFrame: CGRect(
                x: panelMinX,
                y: screenFrame.maxY - topInset,
                width: panelWidth,
                height: topInset
            ),
            earRect: CGRect(x: earOffset, y: 0, width: panelWidth - earOffset, height: topInset)
        )
    }
}
