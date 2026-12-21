import SwiftUI

/// The notch outline: top corners flare outward into the screen edge ("ears"),
/// bottom corners are continuous curves. `width`/`height` are the body,
/// `ear` the flare, `radius` the bottom curve. The path is centered
/// horizontally in the rect it is given and starts at the rect's top.
struct NotchShape: Shape {
    var width: CGFloat
    var height: CGFloat
    var radius: CGFloat
    var ear: CGFloat

    var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<CGFloat, CGFloat>> {
        get { .init(.init(width, height), .init(radius, ear)) }
        set {
            width = newValue.first.first
            height = newValue.first.second
            radius = newValue.second.first
            ear = newValue.second.second
        }
    }

    func path(in rect: CGRect) -> Path {
        let W = max(width, 0), H = max(height, 0), e = max(ear, 0), r = max(radius, 0)
        let F = W + 2 * e
        let p = max(min(1.5 * r, H - e), 0)
        let c = 0.3 * p
        let k = 0.34 * e
        let ox = rect.midX - F / 2
        let oy = rect.minY
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: ox + x, y: oy + y) }

        var path = Path()
        path.move(to: pt(F, 0))
        path.addCurve(to: pt(F - e, e), control1: pt(F - e + k, 0), control2: pt(F - e, k))
        path.addLine(to: pt(F - e, H - p))
        path.addCurve(to: pt(F - e - p, H), control1: pt(F - e, H - c), control2: pt(F - e - c, H))
        path.addLine(to: pt(e + p, H))
        path.addCurve(to: pt(e, H - p), control1: pt(e + c, H), control2: pt(e, H - c))
        path.addLine(to: pt(e, e))
        path.addCurve(to: pt(0, 0), control1: pt(e, k), control2: pt(e - k, 0))
        path.closeSubpath()
        return path
    }
}
