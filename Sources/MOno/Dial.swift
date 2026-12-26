import AppKit

/// Elapsed fraction of the day (0 = midnight, 0.5 = noon), based on wall clock
/// time, so daylight saving changes are followed.
func dayFraction(of date: Date, in timeZone: TimeZone = .autoupdatingCurrent) -> Double {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = timeZone
    let c = calendar.dateComponents([.hour, .minute, .second], from: date)
    return Double(c.hour! * 3600 + c.minute! * 60 + c.second!) / 86_400
}

enum HandShape: String, CaseIterable {
    case needle, baton, lozenge, arrow, ring, dot
}

/// Sky elements to draw, already converted to dial positions.
struct SkyDisplay {
    enum Daylight {
        case arc(rise: Double, set: Double)
        case allDay, none
    }
    var daylight: Daylight = .none
    /// Phase from 0 to 1; nil hides the moon.
    var moonPhase: Double?
    /// In the southern hemisphere the moon waxes from the left.
    var southern = false
}

struct DialStyle {
    var background: NSColor
    var text: NSColor
    var hand: NSColor
    var handShape: HandShape = .needle
    var font: (CGFloat) -> NSFont
}

/// Draws the 24-hour dial, midnight at the top. Numerals sit outside the ticks
/// so the hand never covers them.
enum Dial {
    static func draw(in rect: CGRect, context ctx: CGContext, fraction: Double, style: DialStyle,
                     sky: SkyDisplay = SkyDisplay()) {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2

        func point(_ fraction: Double, _ r: CGFloat) -> CGPoint {
            let a = fraction * 2 * .pi
            return CGPoint(x: center.x + sin(a) * r * radius, y: center.y + cos(a) * r * radius)
        }

        ctx.setFillColor(style.background.cgColor)
        ctx.fillEllipse(in: CGRect(x: center.x - radius, y: center.y - radius,
                                   width: radius * 2, height: radius * 2))

        // One tick per quarter hour.
        ctx.setLineCap(.round)
        for i in 0..<96 {
            let hour = i % 4 == 0, half = i % 2 == 0
            let inner: CGFloat = hour ? 0.635 : (half ? 0.67 : 0.685)
            let alpha: CGFloat = hour ? 0.9 : (half ? 0.5 : 0.3)
            ctx.setStrokeColor(style.text.withAlphaComponent(alpha).cgColor)
            ctx.setLineWidth(max(0.5, radius * (hour ? 0.013 : 0.008)))
            ctx.move(to: point(Double(i) / 96, inner))
            ctx.addLine(to: point(Double(i) / 96, 0.71))
            ctx.strokePath()
        }

        // Daylight arc, between the ticks and the numerals.
        let sun = CGColor(srgbRed: 0.96, green: 0.65, blue: 0.14, alpha: 1)
        ctx.setStrokeColor(sun)
        ctx.setFillColor(sun)
        ctx.setLineWidth(max(1, radius * 0.014))
        switch sky.daylight {
        case let .arc(rise, set):
            ctx.addArc(center: center, radius: radius * 0.742, startAngle: .pi / 2 - rise * 2 * .pi,
                       endAngle: .pi / 2 - set * 2 * .pi, clockwise: true)
            ctx.strokePath()
            for end in [rise, set] {
                let p = point(end, 0.742), r = radius * 0.02
                ctx.fillEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
            }
        case .allDay:
            let r = radius * 0.742
            ctx.strokeEllipse(in: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
        case .none:
            break
        }

        if let phase = sky.moonPhase {
            drawMoon(phase: phase, southern: sky.southern, center: point(0, 0.37), radius: radius * 0.11, in: ctx)
        }

        // Even hours, optically centered on the digit height.
        let font = style.font(radius * 0.135)
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font, .foregroundColor: style.text,
        ]
        for hour in stride(from: 0, to: 24, by: 2) {
            let line = CTLineCreateWithAttributedString(
                NSAttributedString(string: "\(hour)", attributes: attributes))
            let width = CTLineGetTypographicBounds(line, nil, nil, nil)
            let p = point(Double(hour) / 24, 0.845)
            ctx.textMatrix = .identity
            ctx.textPosition = CGPoint(x: p.x - width / 2, y: p.y - font.capHeight / 2)
            CTLineDraw(line, ctx)
        }

        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        ctx.rotate(by: -fraction * 2 * .pi)
        ctx.scaleBy(x: radius, y: radius)
        ctx.setFillColor(style.hand.cgColor)
        ctx.setStrokeColor(style.hand.cgColor)
        drawHand(style.handShape, in: ctx)
        ctx.restoreGState()
    }

    private static func drawMoon(phase: Double, southern: Bool, center: CGPoint, radius: CGFloat, in ctx: CGContext) {
        let shade = CGColor(srgbRed: 0.27, green: 0.30, blue: 0.37, alpha: 1)
        ctx.setFillColor(shade)
        ctx.fillEllipse(in: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))

        // Lit part: half of the limb, then back along the terminator, a
        // half-ellipse whose width follows the phase.
        let waxing = phase < 0.5
        let side: CGFloat = waxing != southern ? 1 : -1
        let terminator = cos(phase * 2 * .pi)
        let inner = radius * 0.93
        let steps = (0...48).map { Double($0) / 48 * .pi }
        ctx.addLines(between: steps.map { CGPoint(x: center.x + side * inner * sin($0), y: center.y + inner * cos($0)) }
            + steps.reversed().map { CGPoint(x: center.x + side * inner * terminator * sin($0), y: center.y + inner * cos($0)) })
        ctx.closePath()
        ctx.setFillColor(CGColor(srgbRed: 0.96, green: 0.90, blue: 0.72, alpha: 1))
        ctx.fillPath()
    }

    /// Hand pointing up, in a coordinate system where the dial radius is 1.
    /// They all stop at `reach`, just short of the ticks.
    private static func drawHand(_ shape: HandShape, in ctx: CGContext) {
        let reach: CGFloat = 0.625

        func polygon(_ points: [(CGFloat, CGFloat)]) {
            ctx.addLines(between: points.map { CGPoint(x: $0.0, y: $0.1) })
            ctx.closePath()
            ctx.fillPath()
        }
        func disc(_ y: CGFloat, _ r: CGFloat) {
            ctx.fillEllipse(in: CGRect(x: -r, y: y - r, width: r * 2, height: r * 2))
        }
        func line(_ from: CGFloat, _ to: CGFloat, width: CGFloat) {
            ctx.setLineWidth(width)
            ctx.move(to: CGPoint(x: 0, y: from))
            ctx.addLine(to: CGPoint(x: 0, y: to))
            ctx.strokePath()
        }

        switch shape {
        case .needle:
            polygon([(-0.020, -0.13), (-0.006, reach), (0.006, reach), (0.020, -0.13)])
            disc(0, 0.045)
        case .baton:
            ctx.setLineCap(.round)
            line(0, reach - 0.0175, width: 0.035)
            disc(0, 0.045)
        case .lozenge:
            polygon([(0, -0.10), (-0.045, 0.16), (0, reach), (0.045, 0.16)])
        case .arrow:
            line(-0.13, reach - 0.10, width: 0.016)
            polygon([(-0.045, reach - 0.12), (0, reach), (0.045, reach - 0.12)])
            disc(0, 0.035)
        case .ring:
            let y: CGFloat = 0.42, r: CGFloat = 0.055
            line(-0.13, y - r, width: 0.018)
            ctx.strokeEllipse(in: CGRect(x: -r, y: y - r, width: r * 2, height: r * 2))
            polygon([(-0.012, y + r), (-0.004, reach), (0.004, reach), (0.012, y + r)])
            disc(0, 0.045)
        case .dot:
            disc(reach - 0.06, 0.05)
        }
    }
}
