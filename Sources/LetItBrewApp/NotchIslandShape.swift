import SwiftUI

struct NotchIslandShape: Shape {
    var shoulder: CGFloat
    var cornerRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        let width = rect.width
        let height = rect.height
        let s = shoulder
        let r = cornerRadius
        var path = Path()
        path.move(to: CGPoint(x: 0, y: 0))
        path.addLine(to: CGPoint(x: width, y: 0))
        path.addQuadCurve(to: CGPoint(x: width - s, y: s), control: CGPoint(x: width - s, y: 0))
        path.addLine(to: CGPoint(x: width - s, y: height - r))
        path.addQuadCurve(to: CGPoint(x: width - s - r, y: height), control: CGPoint(x: width - s, y: height))
        path.addLine(to: CGPoint(x: s + r, y: height))
        path.addQuadCurve(to: CGPoint(x: s, y: height - r), control: CGPoint(x: s, y: height))
        path.addLine(to: CGPoint(x: s, y: s))
        path.addQuadCurve(to: CGPoint(x: 0, y: 0), control: CGPoint(x: s, y: 0))
        path.closeSubpath()
        return path.offsetBy(dx: rect.minX, dy: rect.minY)
    }
}
