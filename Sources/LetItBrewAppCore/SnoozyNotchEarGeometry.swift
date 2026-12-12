import CoreGraphics

public struct SnoozyNotchEarGeometry: Equatable, Sendable {
    public static let earPadding: CGFloat = 8

    public let panelFrame: CGRect
    public let islandRect: CGRect
    public let earRect: CGRect
    public let notchRect: CGRect
    public let shoulder: CGFloat
    public let cornerRadius: CGFloat
    private let screenFrame: CGRect

    public static func resolve(
        screenFrame: CGRect,
        topInset: CGFloat,
        auxiliaryTopLeftMaxX: CGFloat? = nil,
        auxiliaryTopRightMinX: CGFloat?
    ) -> SnoozyNotchEarGeometry? {
        guard topInset > 0, let earMinX = auxiliaryTopRightMinX else { return nil }
        let shoulder = (topInset * 7 / 32).rounded()
        let cornerRadius = (topInset * 10 / 32).rounded()
        let notchMinX = auxiliaryTopLeftMaxX ?? screenFrame.midX * 2 - earMinX
        let earWidth = topInset + earPadding
        let panelMinX = (notchMinX - shoulder).rounded(.down)
        let panelMaxX = (earMinX + earWidth + shoulder).rounded(.up)
        return SnoozyNotchEarGeometry(
            panelFrame: CGRect(
                x: panelMinX,
                y: screenFrame.maxY - topInset,
                width: panelMaxX - panelMinX,
                height: topInset
            ),
            islandRect: CGRect(
                x: notchMinX - shoulder - panelMinX,
                y: 0,
                width: earMinX - notchMinX + earWidth + 2 * shoulder,
                height: topInset
            ),
            earRect: CGRect(x: earMinX - panelMinX, y: 0, width: earWidth, height: topInset),
            notchRect: CGRect(
                x: notchMinX,
                y: screenFrame.maxY - topInset,
                width: earMinX - notchMinX,
                height: topInset
            ),
            shoulder: shoulder,
            cornerRadius: cornerRadius,
            screenFrame: screenFrame
        )
    }

    public func openFrame(size: CGSize) -> CGRect {
        let width = size.width.rounded(.up)
        let height = size.height.rounded(.up)
        let centred = (notchRect.midX - width / 2).rounded(.down)
        return CGRect(
            x: max(screenFrame.minX, min(centred, screenFrame.maxX - width)),
            y: screenFrame.maxY - height,
            width: width,
            height: height
        )
    }
}
