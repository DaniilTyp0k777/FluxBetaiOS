import SwiftUI

/// Message bubble outline. The tail sits in a `BubbleShape.tailWidth` margin on the sender side
/// (bottom corner); grouped messages get a small corner on the sender side instead of a tail.
struct BubbleShape: Shape {
    var radius: CGFloat
    var outgoing: Bool
    var tail: Bool
    var groupedTop: Bool = false
    var groupedBottom: Bool = false

    static let tailWidth: CGFloat = 6
    private static let small: CGFloat = 6

    var animatableData: CGFloat {
        get { radius }
        set { radius = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let tw = Self.tailWidth
        let b = CGRect(x: rect.minX, y: rect.minY, width: max(rect.width - tw, 1), height: rect.height)
        let limit = min(b.width, b.height) / 2
        let r = min(radius, limit)
        let s = min(Self.small, limit)
        let rTR = groupedTop ? s : r
        let rBR: CGFloat = tail ? 0 : (groupedBottom ? s : r)
        var p = Path()
        p.move(to: CGPoint(x: b.minX + r, y: b.minY))
        p.addArc(tangent1End: CGPoint(x: b.maxX, y: b.minY), tangent2End: CGPoint(x: b.maxX, y: b.maxY), radius: rTR)
        if tail {
            p.addLine(to: CGPoint(x: b.maxX, y: b.maxY - 10))
            p.addQuadCurve(to: CGPoint(x: b.maxX + tw, y: b.maxY), control: CGPoint(x: b.maxX + 0.5, y: b.maxY - 1.5))
            p.addLine(to: CGPoint(x: b.maxX - 10, y: b.maxY))
        } else {
            p.addArc(tangent1End: CGPoint(x: b.maxX, y: b.maxY), tangent2End: CGPoint(x: b.minX, y: b.maxY), radius: rBR)
        }
        p.addArc(tangent1End: CGPoint(x: b.minX, y: b.maxY), tangent2End: CGPoint(x: b.minX, y: b.minY), radius: r)
        p.addArc(tangent1End: CGPoint(x: b.minX, y: b.minY), tangent2End: CGPoint(x: b.maxX, y: b.minY), radius: r)
        p.closeSubpath()
        if outgoing { return p }
        let mirror = CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: rect.minX + rect.maxX, ty: 0)
        return p.applying(mirror)
    }
}
