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
    case sword, leaf, drop, skeleton, triangle, sector
    case neon, beam, comet, segments, chevrons, reticle, circuit, blade
}

enum DialLayout: String, CaseIterable {
    case midnightTop, noonTop, twelve

    /// Turns per day.
    var speed: Double { self == .twelve ? 2 : 1 }

    /// Position on the dial for a fraction of the day, in turns from the top.
    func position(_ dayFraction: Double) -> Double {
        switch self {
        case .midnightTop: dayFraction
        case .noonTop: (dayFraction + 0.5).truncatingRemainder(dividingBy: 1)
        case .twelve: (dayFraction * 2).truncatingRemainder(dividingBy: 1)
        }
    }
}

/// Sky elements to draw, already converted to dial positions (in turns).
struct SkyDisplay {
    struct Arc {
        var start: Double
        var length: Double
        /// Whether each end is an actual sunrise or sunset, marked by a dot.
        var marksStart = false
        var marksEnd = false
    }
    struct Glow {
        var start: Double
        var length: Double
        /// From 0 (night) to 1 (sun on the horizon).
        var strength: Double
    }
    var daylight: [Arc] = []
    var twilight: [Glow] = []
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
    /// Picture drawn over the background color, with the same opacity.
    var backdrop: Backdrop?
    var font: (CGFloat) -> NSFont
}

/// Draws the 24-hour or 12-hour dial. Numerals sit outside the ticks
/// so the hand never covers them.
enum Dial {
    /// Hand length, relative to the dial radius.
    private static let reach: CGFloat = 0.625

    static func draw(in rect: CGRect, context ctx: CGContext, fraction: Double, style: DialStyle,
                     layout: DialLayout = .midnightTop,
                     sky: SkyDisplay = SkyDisplay()) {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2

        func point(_ fraction: Double, _ r: CGFloat) -> CGPoint {
            let a = fraction * 2 * .pi
            return CGPoint(x: center.x + sin(a) * r * radius, y: center.y + cos(a) * r * radius)
        }

        if style.backdrop == nil {
            ctx.setFillColor(style.background.cgColor)
            ctx.fillEllipse(in: CGRect(x: center.x - radius, y: center.y - radius,
                                       width: radius * 2, height: radius * 2))
        }

        if let backdrop = style.backdrop {
            let disc = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
            let pixels = Int(abs(ctx.convertToDeviceSpace(disc.size).width).rounded())
            if let image = backdrop.image(pixels: pixels) {
                ctx.saveGState()
                ctx.setAlpha(style.background.alphaComponent)
                ctx.draw(image, in: disc)
                ctx.restoreGState()
            }
        }

        // One tick per quarter hour, or per 10 minutes on the 12-hour dial.
        let ticks = layout == .twelve ? 72 : 96, perHour = layout == .twelve ? 6 : 4
        ctx.setLineCap(.round)
        for i in 0..<ticks {
            let hour = i % perHour == 0, half = i % (perHour / 2) == 0
            let inner: CGFloat = hour ? 0.635 : (half ? 0.67 : 0.685)
            let alpha: CGFloat = hour ? 0.9 : (half ? 0.5 : 0.3)
            ctx.setStrokeColor(style.text.withAlphaComponent(alpha).cgColor)
            ctx.setLineWidth(max(0.5, radius * (hour ? 0.013 : 0.008)))
            ctx.move(to: point(Double(i) / Double(ticks), inner))
            ctx.addLine(to: point(Double(i) / Double(ticks), 0.71))
            ctx.strokePath()
        }

        // Twilight then daylight, between the ticks and the numerals.
        let skyRadius = radius * 0.742
        func arc(_ start: Double, _ length: Double) {
            let path = CGMutablePath()
            path.addRelativeArc(center: center, radius: skyRadius, startAngle: .pi / 2 - start * 2 * .pi, delta: -length * 2 * .pi)
            ctx.addPath(path)
            ctx.strokePath()
        }
        ctx.setLineWidth(max(1, radius * 0.014))
        ctx.setLineCap(.butt)
        for glow in sky.twilight {
            // From the sun's orange to a fading blue.
            let k = glow.strength
            ctx.setStrokeColor(CGColor(srgbRed: 0.36 + 0.60 * k, green: 0.42 + 0.23 * k, blue: 0.85 - 0.71 * k, alpha: 0.1 + 0.9 * k))
            arc(glow.start, glow.length)
        }
        let sun = CGColor(srgbRed: 0.96, green: 0.65, blue: 0.14, alpha: 1)
        ctx.setStrokeColor(sun)
        ctx.setFillColor(sun)
        for day in sky.daylight {
            arc(day.start, day.length)
            for (marked, position) in [(day.marksStart, day.start), (day.marksEnd, day.start + day.length)] where marked {
                let p = point(position, 0.742), r = radius * 0.02
                ctx.fillEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
            }
        }

        // Elapsed part of the day, or half-day on the 12-hour dial. Below the
        // moon so as not to alter its phase.
        let hand = layout.position(fraction)
        if style.handShape == .sector {
            let origin = layout.position(0)
            let elapsed = layout == .twelve ? hand : fraction
            ctx.setFillColor(style.hand.withAlphaComponent(0.22).cgColor)
            let path = CGMutablePath()
            path.move(to: center)
            path.addRelativeArc(center: center, radius: radius * reach, startAngle: .pi / 2 - origin * 2 * .pi, delta: -elapsed * 2 * .pi)
            path.closeSubpath()
            ctx.addPath(path)
            ctx.fillPath()
        }

        if let phase = sky.moonPhase {
            drawMoon(phase: phase, southern: sky.southern, center: point(0, 0.37), radius: radius * 0.11, in: ctx)
        }

        // Even hours (all twelve on the 12-hour dial), optically centered on the
        // digit height.
        let font = style.font(radius * 0.135)
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font, .foregroundColor: style.text,
        ]
        let numerals = layout == .twelve
            ? (1...12).map { ($0, Double($0) / 12) }
            : stride(from: 0, to: 24, by: 2).map { ($0, layout.position(Double($0) / 24)) }
        for (hour, position) in numerals {
            let line = CTLineCreateWithAttributedString(
                NSAttributedString(string: "\(hour)", attributes: attributes))
            let width = CTLineGetTypographicBounds(line, nil, nil, nil)
            let p = point(position, 0.845)
            ctx.textMatrix = .identity
            ctx.textPosition = CGPoint(x: p.x - width / 2, y: p.y - font.capHeight / 2)
            CTLineDraw(line, ctx)
        }

        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        ctx.rotate(by: -hand * 2 * .pi)
        ctx.scaleBy(x: radius, y: radius)
        ctx.setFillColor(style.hand.cgColor)
        ctx.setStrokeColor(style.hand.cgColor)
        if style.backdrop != nil {
            // Halo that sets the hand apart from the picture. Shadows are measured
            // in device pixels, whatever the current scale.
            let blur = ctx.convertToDeviceSpace(CGSize(width: 0.05, height: 0)), size = hypot(blur.width, blur.height)
            ctx.setShadow(offset: .zero, blur: size, color: style.background.withAlphaComponent(1).cgColor)
            ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        }
        drawHand(style.handShape, color: style.hand, in: ctx)
        if style.backdrop != nil { ctx.endTransparencyLayer() }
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
    private static func drawHand(_ shape: HandShape, color: NSColor, in ctx: CGContext) {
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

        func fade(_ alpha: CGFloat) {
            ctx.setStrokeColor(color.withAlphaComponent(alpha).cgColor)
            ctx.setFillColor(color.withAlphaComponent(alpha).cgColor)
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
        case .sword:
            line(-0.13, 0.1, width: 0.022)
            polygon([(-0.011, 0.08), (-0.042, reach - 0.15), (0, reach), (0.042, reach - 0.15), (0.011, 0.08)])
            disc(0, 0.045)
        case .leaf:
            line(-0.13, 0.12, width: 0.018)
            ctx.move(to: CGPoint(x: 0, y: 0.08))
            ctx.addCurve(to: CGPoint(x: 0, y: reach), control1: CGPoint(x: -0.085, y: 0.26), control2: CGPoint(x: -0.03, y: 0.42))
            ctx.addCurve(to: CGPoint(x: 0, y: 0.08), control1: CGPoint(x: 0.03, y: 0.42), control2: CGPoint(x: 0.085, y: 0.26))
            ctx.fillPath()
            disc(0, 0.04)
        case .drop:
            let y: CGFloat = 0.42, r: CGFloat = 0.055
            line(-0.13, y, width: 0.018)
            disc(y, r)
            // Tangent to the disc, so that the drop has no visible corner.
            let d = reach - y, tx = r * (1 - r * r / (d * d)).squareRoot(), ty = r * r / d
            polygon([(-tx, y + ty), (0, reach), (tx, y + ty)])
            disc(0, 0.04)
        case .skeleton:
            let w: CGFloat = 0.03
            ctx.setLineWidth(0.012)
            ctx.setLineJoin(.round)
            ctx.addLines(between: [CGPoint(x: -w, y: 0.05), CGPoint(x: -w, y: reach - 0.08), CGPoint(x: 0, y: reach - 0.01),
                                   CGPoint(x: w, y: reach - 0.08), CGPoint(x: w, y: 0.05)])
            ctx.strokePath()
            ctx.strokeEllipse(in: CGRect(x: -0.055, y: -0.055, width: 0.11, height: 0.11))
        case .triangle:
            polygon([(-0.055, reach - 0.11), (0, reach), (0.055, reach - 0.11)])
        case .sector:
            line(0, reach, width: 0.014)
            disc(0, 0.03)
        case .neon:
            // A bright tube in a halo made of ever wider, fainter strokes.
            ctx.setLineCap(.round)
            fade(0.09)
            for width in stride(from: 0.13, through: 0.03, by: -0.02) { line(0.12, reach - 0.065, width: width) }
            fade(1)
            line(0.12, reach - 0.065, width: 0.022)
            ctx.setStrokeColor(CGColor(gray: 1, alpha: 0.75))
            line(0.12, reach - 0.065, width: 0.007)
        case .beam:
            // Light cone, brighter towards the tip.
            let slices = 40
            for i in 0..<slices {
                let a = reach * CGFloat(i) / CGFloat(slices), b = reach * CGFloat(i + 1) / CGFloat(slices)
                let k = CGFloat(i + 1) / CGFloat(slices)
                fade(0.04 + 0.5 * k * k)
                polygon([(-0.09 * a / reach, a), (-0.09 * b / reach, b), (0.09 * b / reach, b), (0.09 * a / reach, a)])
            }
            fade(1)
            line(0, reach, width: 0.010)
        case .comet:
            // The tail covers the path of the last sixth of a turn.
            let y = reach - 0.05, steps = 60
            ctx.setLineCap(.butt)
            for i in 0..<steps {
                let k = 1 - CGFloat(i) / CGFloat(steps), step = CGFloat.pi / 3 / CGFloat(steps)
                let start = .pi / 2 + CGFloat(i) * step
                fade(0.75 * k * k)
                ctx.setLineWidth(0.012 + 0.05 * k)
                let path = CGMutablePath()
                path.addRelativeArc(center: .zero, radius: y, startAngle: start, delta: step)
                ctx.addPath(path)
                ctx.strokePath()
            }
            fade(1)
            disc(y, 0.045)
        case .segments:
            // Level meter: six bars, lit up to the tip.
            let count = 6, first: CGFloat = 0.12, gap: CGFloat = 0.018
            let height = (reach - first - gap * CGFloat(count - 1)) / CGFloat(count)
            for i in 0..<count {
                fade(0.35 + 0.65 * CGFloat(i) / CGFloat(count - 1))
                ctx.fill(CGRect(x: -0.02, y: first + CGFloat(i) * (height + gap), width: 0.04, height: height))
            }
        case .chevrons:
            ctx.setLineJoin(.miter)
            ctx.setLineWidth(0.024)
            for i in 0..<4 {
                let y = reach - 0.02 - CGFloat(i) * 0.09
                fade(1 - 0.24 * CGFloat(i))
                ctx.addLines(between: [CGPoint(x: -0.05, y: y - 0.05), CGPoint(x: 0, y: y), CGPoint(x: 0.05, y: y - 0.05)])
                ctx.strokePath()
            }
        case .reticle:
            // Sight: four arcs around a dot, and a thin line to the center.
            let y = reach - 0.075, r: CGFloat = 0.065
            ctx.setLineWidth(0.014)
            for i in 0..<4 {
                let path = CGMutablePath()
                path.addRelativeArc(center: CGPoint(x: 0, y: y), radius: r, startAngle: CGFloat(i) * .pi / 2 + 0.3, delta: .pi / 2 - 0.6)
                ctx.addPath(path)
                ctx.strokePath()
            }
            disc(y, 0.018)
            fade(0.6)
            line(0.06, y - r - 0.02, width: 0.008)
            fade(1)
            ctx.setLineWidth(0.012)
            ctx.strokeEllipse(in: CGRect(x: -0.035, y: -0.035, width: 0.07, height: 0.07))
        case .circuit:
            // Printed track with a bend, ending on a pad.
            let y = reach - 0.035, r: CGFloat = 0.028
            ctx.setLineWidth(0.014)
            ctx.setLineJoin(.round)
            ctx.addLines(between: [CGPoint(x: 0, y: 0.04), CGPoint(x: 0, y: 0.16), CGPoint(x: 0.04, y: 0.20), CGPoint(x: 0.04, y: 0.36),
                                   CGPoint(x: 0, y: 0.40), CGPoint(x: 0, y: y - r)])
            ctx.strokePath()
            ctx.strokeEllipse(in: CGRect(x: -r, y: y - r, width: r * 2, height: r * 2))
            fade(0.5)
            ctx.addLines(between: [CGPoint(x: 0, y: 0.16), CGPoint(x: -0.04, y: 0.20), CGPoint(x: -0.04, y: 0.29)])
            ctx.strokePath()
            ctx.fillEllipse(in: CGRect(x: -0.057, y: 0.28, width: 0.034, height: 0.034))
            fade(1)
            ctx.fill(CGRect(x: -0.045, y: -0.045, width: 0.09, height: 0.09))
        case .blade:
            // Two facets, one in the shade, split from a floating core.
            fade(0.55)
            polygon([(0, 0.10), (-0.05, 0.17), (0, reach)])
            fade(1)
            polygon([(0, 0.10), (0.05, 0.17), (0, reach)])
            polygon([(0, 0.05), (0.05, 0), (0, -0.05), (-0.05, 0)])
        }
    }
}
