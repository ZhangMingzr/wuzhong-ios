import SwiftUI
import UIKit

// 照安卓 IconView：纯 Canvas 手绘线性图标，不塞图片，不用 SF Symbols
// kind: target / people / crate / gear / cards / snow / grass / volley / bomb / wall
struct AndroidIcon: UIViewRepresentable {
    let kind: String
    var tint: UIColor = UIColor(red: 0.949, green: 0.965, blue: 0.988, alpha: 1)

    func makeUIView(context: Context) -> IconCanvas {
        let v = IconCanvas()
        v.kind = kind
        v.tint = tint
        return v
    }

    func updateUIView(_ uiView: IconCanvas, context: Context) {
        uiView.kind = kind
        uiView.tint = tint
        uiView.setNeedsDisplay()
    }
}

final class IconCanvas: UIView {
    var kind: String = "target"
    var tint: UIColor = .white

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
        isUserInteractionEnabled = false
        contentMode = .redraw
    }
    required init?(coder: NSCoder) { fatalError("no nib") }

    override func draw(_ rect: CGRect) {
        guard let c = UIGraphicsGetCurrentContext() else { return }
        let w = bounds.width, h = bounds.height
        let u = min(w, h) / 48.0
        let cx = w / 2, cy = h / 2

        let st = tint
        let lw = 3.4 * u
        c.setStrokeColor(st.cgColor)
        c.setLineWidth(lw)
        c.setLineCap(.round)
        c.setLineJoin(.round)

        func line(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat) {
            c.move(to: CGPoint(x: cx + x1 * u, y: cy + y1 * u))
            c.addLine(to: CGPoint(x: cx + x2 * u, y: cy + y2 * u))
            c.strokePath()
        }
        func circle(_ r: CGFloat, _ fill: Bool) {
            let rr = CGRect(x: cx - r * u, y: cy - r * u, width: 2 * r * u, height: 2 * r * u)
            if fill { c.setFillColor(st.cgColor); c.fillEllipse(in: rr) } else { c.strokeEllipse(in: rr) }
        }
        func circleAt(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ fill: Bool) {
            let rr = CGRect(x: cx + x * u - r * u, y: cy + y * u - r * u, width: 2 * r * u, height: 2 * r * u)
            if fill { c.setFillColor(st.cgColor); c.fillEllipse(in: rr) } else { c.strokeEllipse(in: rr) }
        }
        func rrect(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat, _ r: CGFloat, _ fill: Bool) {
            let rr = CGRect(x: cx + x1 * u, y: cy + y1 * u, width: (x2 - x1) * u, height: (y2 - y1) * u)
            let path = UIBezierPath(roundedRect: rr, cornerRadius: r * u)
            if fill { c.setFillColor(st.cgColor); path.fill() } else { path.stroke() }
        }

        switch kind {
        case "target":
            circle(17, false); circle(11, false); circle(3.4, true)
            line(0, -14, 0, -19.5); line(0, 14, 0, 19.5)
            line(-14, 0, -19.5, 0); line(14, 0, 19.5, 0)
        case "people":
            circleAt(-8.5, -6.5, 5.8, false); circleAt(8.5, -6.5, 5.8, false)
            let a1 = CGRect(x: cx - 16.5 * u, y: cy + 0.5 * u, width: 16 * u, height: 16.5 * u)
            c.addArc(center: CGPoint(x: a1.midX, y: a1.midY), radius: a1.width / 2,
                     startAngle: .pi * 195 / 180, endAngle: .pi * 345 / 180, clockwise: false)
            c.strokePath()
            let a2 = CGRect(x: cx + 0.5 * u, y: cy + 0.5 * u, width: 16 * u, height: 16.5 * u)
            c.addArc(center: CGPoint(x: a2.midX, y: a2.midY), radius: a2.width / 2,
                     startAngle: .pi * 195 / 180, endAngle: .pi * 345 / 180, clockwise: false)
            c.strokePath()
            line(-4, 9.5, 4, 9.5)
        case "crate":
            rrect(-15, -9, 15, 16, 3, false)
            line(-15, -1, 15, -1)
            line(-9, -9, -9, 16); line(9, -9, 9, 16)
            rrect(10, -15, 20, -4, 2, true)
        case "gear":
            let teeth = 8
            c.setFillColor(st.cgColor)
            for i in 0..<teeth {
                let a = 2 * .pi * Double(i) / Double(teeth)
                let r1 = 9.5 * u, r2 = 15.5 * u
                let half = 0.20
                let das: [Double] = [-half, -half * 0.75, half * 0.75, half]
                let rs: [Double] = [r1, r2, r2, r1]
                var pts: [CGPoint] = []
                for k in 0..<4 {
                    pts.append(CGPoint(x: cx + CGFloat(cos(a + das[k])) * rs[k],
                                       y: cy + CGFloat(sin(a + das[k])) * rs[k]))
                }
                let p = UIBezierPath()
                p.move(to: pts[0])
                for k in 1..<4 { p.addLine(to: pts[k]) }
                p.close()
                p.fill()
            }
            // 中心孔：CLEAR 抠透明（安卓 PorterDuff CLEAR）
            c.setBlendMode(.clear)
            c.fillEllipse(in: CGRect(x: cx - 5.4 * u, y: cy - 5.4 * u, width: 10.8 * u, height: 10.8 * u))
            c.setBlendMode(.normal)
        case "cards":
            rrect(-13, -15, 5, 15, 3, false)
            rrect(-4, -11, 13, 17, 3, false)
        case "snow":
            for i in 0..<3 {
                let a = Double(i) * .pi / 3
                line(CGFloat(-cos(a) * 14), CGFloat(-sin(a) * 14),
                     CGFloat(cos(a) * 14), CGFloat(sin(a) * 14))
                for s in [-1, 1] {
                    let aa = a + Double(s) * 0.9
                    line(CGFloat(cos(a) * 9), CGFloat(sin(a) * 9),
                         CGFloat(cos(a) * 9 + cos(aa) * 5), CGFloat(sin(a) * 9 + sin(aa) * 5))
                }
            }
        case "grass":
            let blades: [[CGFloat]] = [[-7, 15, -2, 0], [-2, 15, 3, -5], [3, 15, 8, -2], [8, 15, 13, 2]]
            for b in blades { line(b[0], b[1], b[2], b[3]) }
            line(-15, 16, 15, 16)
        case "volley":
            line(-14, -12, -14, 15); line(14, -12, 14, 15)
            line(-14, -4, 14, -4)
            for x in [-7, 0, 7] { line(CGFloat(x), -4, CGFloat(x), 14) }
            line(-14, 5, 14, 5); line(-14, 14, 14, 14)
        case "bomb":
            circleAt(0, 1, 11.5, true)
            line(6, -9, 11, -15); line(11, -15, 15, -11); line(15, -17, 18, -13)
        case "wall":
            rrect(-15, -2, 15, 15, 0, false)
            for i in 0..<4 {
                let x = -15 + CGFloat(i) * 7.5
                rrect(x, -12, x + 5, -2, 0, true)
            }
        default:
            circle(12, false)
        }
    }
}
