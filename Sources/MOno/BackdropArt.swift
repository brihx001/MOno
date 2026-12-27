import AppKit

/// Drawing tools for the backdrops, on the unit disc with y pointing up. Random
/// values come from a fixed seed: a picture is the same at every size.
struct Brush {
    private let ctx: CGContext
    private var state: UInt64

    init(_ ctx: CGContext, seed: UInt64) {
        self.ctx = ctx
        state = seed &* 0x9E37_79B9_7F4A_7C15
    }

    // MARK: Tools

    /// SplitMix64.
    private mutating func random(_ range: ClosedRange<CGFloat> = 0...1) -> CGFloat {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        z ^= z >> 31
        return range.lowerBound + (range.upperBound - range.lowerBound) * CGFloat(z >> 11) / CGFloat(1 << 53)
    }

    private mutating func pick(_ colors: [String]) -> String { colors[min(Int(random() * CGFloat(colors.count)), colors.count - 1)] }

    private func color(_ hex: String, _ alpha: CGFloat = 1) -> CGColor { NSColor(hex: hex)!.withAlphaComponent(alpha).cgColor }

    func fill(_ hex: String) {
        ctx.setFillColor(color(hex))
        ctx.fill(CGRect(x: -1, y: -1, width: 2, height: 2))
    }

    /// Vertical gradient, from top to bottom.
    private func gradient(_ colors: [String], from top: CGFloat = 1, to bottom: CGFloat = -1) {
        let g = CGGradient(colorsSpace: ctx.colorSpace, colors: colors.map { color($0) } as CFArray, locations: nil)!
        ctx.saveGState()
        ctx.clip(to: CGRect(x: -1, y: bottom, width: 2, height: top - bottom))
        ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: top), end: CGPoint(x: 0, y: bottom), options: [])
        ctx.restoreGState()
    }

    private func glow(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ hex: String, _ alpha: CGFloat) {
        let g = CGGradient(colorsSpace: ctx.colorSpace, colors: [color(hex, alpha), color(hex, 0)] as CFArray, locations: nil)!
        let p = CGPoint(x: x, y: y)
        ctx.drawRadialGradient(g, startCenter: p, startRadius: 0, endCenter: p, endRadius: r, options: [])
    }

    private func oval(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ hex: String, _ alpha: CGFloat = 1) {
        ctx.setFillColor(color(hex, alpha))
        ctx.fillEllipse(in: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2))
    }

    private func disc(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ hex: String, _ alpha: CGFloat = 1) { oval(x, y, r, r, hex, alpha) }

    private func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ hex: String, _ alpha: CGFloat = 1, width: CGFloat) {
        ctx.setStrokeColor(color(hex, alpha))
        ctx.setLineWidth(width)
        ctx.strokeEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
    }

    private func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ hex: String, _ alpha: CGFloat = 1) {
        ctx.setFillColor(color(hex, alpha))
        ctx.fill(CGRect(x: x, y: y, width: w, height: h))
    }

    private func shape(_ points: [(CGFloat, CGFloat)], _ hex: String, _ alpha: CGFloat = 1) {
        ctx.setFillColor(color(hex, alpha))
        ctx.addLines(between: points.map { CGPoint(x: $0.0, y: $0.1) })
        ctx.closePath()
        ctx.fillPath()
    }

    private func line(_ points: [(CGFloat, CGFloat)], _ hex: String, _ alpha: CGFloat = 1, width: CGFloat) {
        ctx.setStrokeColor(color(hex, alpha))
        ctx.setLineWidth(width)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.addLines(between: points.map { CGPoint(x: $0.0, y: $0.1) })
        ctx.strokePath()
    }

    /// Draws `body` around the origin, moved, scaled and turned (in radians).
    private mutating func at(_ x: CGFloat, _ y: CGFloat, scale: CGFloat = 1, angle: CGFloat = 0, _ body: (inout Brush) -> Void) {
        ctx.saveGState()
        ctx.translateBy(x: x, y: y)
        ctx.rotate(by: angle)
        ctx.scaleBy(x: scale, y: scale)
        body(&self)
        ctx.restoreGState()
    }

    /// Ground whose top follows a few sine waves.
    private mutating func hills(_ y: CGFloat, _ height: CGFloat, _ hex: String, waves: CGFloat = 3, _ alpha: CGFloat = 1) {
        let a = random(0...6), b = random(0...6)
        let top = stride(from: CGFloat(-1), through: 1.001, by: 0.02).map { x in
            (x, y + height * (0.65 * sin(x * waves + a) + 0.35 * sin(x * waves * 2.3 + b)))
        }
        shape([(-1, -1)] + top + [(1, -1)], hex, alpha)
    }

    /// Jagged mountains.
    private mutating func peaks(_ y: CGFloat, _ height: CGFloat, _ hex: String, count: Int) {
        var points: [(CGFloat, CGFloat)] = [(-1.1, -1)]
        for i in 0...count {
            let x = -1.1 + 2.2 * CGFloat(i) / CGFloat(count)
            points.append((x + random(-0.05...0.05), y + (i % 2 == 0 ? random(0...0.3) : random(0.6...1)) * height))
        }
        shape(points + [(1.1, -1)], hex)
    }

    private mutating func stars(_ count: Int, above y: CGFloat = -1, _ hex: String = "FFFFFF") {
        for _ in 0..<count {
            disc(random(-1...1), random(y...1), random(0.002...0.008), hex, random(0.35...1))
        }
    }

    private func fir(_ x: CGFloat, _ y: CGFloat, _ h: CGFloat, _ hex: String) {
        rect(x - h * 0.03, y - h * 0.08, h * 0.06, h * 0.12, hex)
        for i in 0..<4 {
            let k = CGFloat(i), w = h * (0.27 - k * 0.05), base = y + h * k * 0.21
            shape([(x - w, base), (x, base + h * 0.4), (x + w, base)], hex)
        }
    }

    private func cloud(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat, _ hex: String, _ alpha: CGFloat = 1) {
        // One layer, so that overlapping puffs do not show through.
        ctx.saveGState()
        ctx.setAlpha(alpha)
        ctx.beginTransparencyLayer(in: CGRect(x: x - s, y: y - 0.4 * s, width: 2 * s, height: s), auxiliaryInfo: nil)
        for (dx, dy, r) in [(-0.62, 0, 0.3), (-0.25, 0.17, 0.4), (0.22, 0.12, 0.45), (0.64, 0, 0.3), (0, -0.05, 0.32)] as [(CGFloat, CGFloat, CGFloat)] {
            disc(x + dx * s, y + dy * s, r * s, hex)
        }
        rect(x - 0.62 * s, y - 0.3 * s, 1.26 * s, 0.32 * s, hex)
        ctx.endTransparencyLayer()
        ctx.restoreGState()
    }

    private func star(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ hex: String, points n: Int = 5, inner: CGFloat = 0.42, _ alpha: CGFloat = 1) {
        shape((0..<2 * n).map { i in
            let a = CGFloat(i) * .pi / CGFloat(n), q = i % 2 == 0 ? r : r * inner
            return (x + sin(a) * q, y + cos(a) * q)
        }, hex, alpha)
    }

    private func heart(_ hex: String) {
        ctx.setFillColor(color(hex))
        ctx.move(to: CGPoint(x: 0, y: -0.9))
        ctx.addCurve(to: CGPoint(x: 0, y: 0.5), control1: CGPoint(x: -1.6, y: 0.2), control2: CGPoint(x: -0.7, y: 1.3))
        ctx.addCurve(to: CGPoint(x: 0, y: -0.9), control1: CGPoint(x: 0.7, y: 1.3), control2: CGPoint(x: 1.6, y: 0.2))
        ctx.fillPath()
    }

    private func leaf(_ hex: String, vein: String) {
        ctx.setFillColor(color(hex))
        ctx.move(to: CGPoint(x: 0, y: -1))
        ctx.addQuadCurve(to: CGPoint(x: 0, y: 1), control: CGPoint(x: -0.95, y: 0))
        ctx.addQuadCurve(to: CGPoint(x: 0, y: -1), control: CGPoint(x: 0.95, y: 0))
        ctx.fillPath()
        line([(0, -1.3), (0, 0.8)], vein, 0.7, width: 0.07)
        for y in [-0.45, -0.05, 0.35] as [CGFloat] { line([(-0.3, y + 0.22), (0, y), (0.3, y + 0.22)], vein, 0.6, width: 0.05) }
    }

    private func gear(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, teeth: Int, turn: CGFloat, _ hex: String, edge: String) {
        let path = CGMutablePath()
        let step = 2 * CGFloat.pi / CGFloat(teeth)
        var outline: [CGPoint] = []
        for i in 0..<teeth {
            for (offset, q) in [(-0.28, 0.86), (-0.17, 1), (0.17, 1), (0.28, 0.86)] as [(CGFloat, CGFloat)] {
                let a = turn + (CGFloat(i) + offset) * step
                outline.append(CGPoint(x: x + cos(a) * r * q, y: y + sin(a) * r * q))
            }
        }
        path.addLines(between: outline)
        path.closeSubpath()
        // Openings between five spokes, and the axle hole.
        for i in 0..<5 {
            let a = turn + CGFloat(i) * 2 * .pi / 5, half: CGFloat = 0.48
            path.addArc(center: CGPoint(x: x, y: y), radius: r * 0.68, startAngle: a - half, endAngle: a + half, clockwise: false, transform: .identity)
            path.addArc(center: CGPoint(x: x, y: y), radius: r * 0.32, startAngle: a + half * 0.8, endAngle: a - half * 0.8, clockwise: true)
            path.closeSubpath()
        }
        path.addEllipse(in: CGRect(x: x - r * 0.1, y: y - r * 0.1, width: r * 0.2, height: r * 0.2))
        ctx.addPath(path)
        ctx.setFillColor(color(hex))
        ctx.fillPath(using: .evenOdd)
        ctx.addPath(path)
        ctx.setStrokeColor(color(edge))
        ctx.setLineWidth(0.008)
        ctx.strokePath()
        circle(x, y, r * 0.76, edge, 0.6, width: 0.006)
    }

    private func snowflake(_ hex: String, _ alpha: CGFloat) {
        for i in 0..<6 {
            let a = CGFloat(i) * .pi / 3
            func p(_ along: CGFloat, _ side: CGFloat) -> (CGFloat, CGFloat) {
                (cos(a) * along - sin(a) * side, sin(a) * along + cos(a) * side)
            }
            line([(0, 0), p(1, 0)], hex, alpha, width: 0.09)
            line([p(0.8, 0.25), p(0.55, 0), p(0.8, -0.25)], hex, alpha, width: 0.07)
        }
    }

    private func bat(_ hex: String) {
        shape([(0, 0.12), (0.08, 0.28), (0.14, 0.14), (0.45, 0.4), (1, 0.3), (0.78, -0.02), (0.55, 0.02), (0.4, -0.18), (0.2, -0.08), (0, -0.35),
               (-0.2, -0.08), (-0.4, -0.18), (-0.55, 0.02), (-0.78, -0.02), (-1, 0.3), (-0.45, 0.4), (-0.14, 0.14), (-0.08, 0.28)], hex)
    }

    private func blossom(_ hex: String, heart: String) {
        for i in 0..<5 {
            let a = CGFloat(i) * 2 * .pi / 5 + 0.3
            oval(cos(a) * 0.55, sin(a) * 0.55, 0.45, 0.45, hex)
        }
        disc(0, 0, 0.24, heart)
    }

    private func bolt(_ points: [(CGFloat, CGFloat)]) {
        for (width, alpha) in [(0.09, 0.10), (0.05, 0.2), (0.028, 0.45)] as [(CGFloat, CGFloat)] { line(points, "AFC8FF", alpha, width: width) }
        line(points, "FFFFFF", width: 0.013)
    }

    // MARK: Pictures

    mutating func paint(_ backdrop: Backdrop) {
        switch backdrop {
        case .steampunk: steampunk()
        case .space: space()
        case .futuristic: futuristic()
        case .nature: nature()
        case .electronic: electronic()
        case .kawaii: kawaii()
        case .desert: desert()
        case .ice: ice()
        case .christmas: christmas()
        case .forest: forest()
        case .city: city()
        case .storm: storm()
        case .ocean: ocean()
        case .aurora: aurora()
        case .volcano: volcano()
        case .autumn: autumn()
        case .sakura: sakura()
        case .halloween: halloween()
        case .zen: zen()
        case .blueprint: blueprint()
        }
    }

    private func steampunk() {
        gradient(["4A2E1A", "24150B"])
        glow(-0.2, 0.3, 1, "B8752E", 0.45)
        gear(0.52, 0.58, 0.42, teeth: 18, turn: 0.1, "5A3A20", edge: "2A190C")
        gear(-0.72, -0.5, 0.4, teeth: 16, turn: 0.2, "5A3A20", edge: "2A190C")
        gear(-0.27, 0.2, 0.44, teeth: 20, turn: 0, "A8743A", edge: "4A2C12")
        gear(0.3, -0.24, 0.33, teeth: 15, turn: 0.12, "C08A45", edge: "553214")
        gear(-0.16, -0.5, 0.2, teeth: 11, turn: 0.2, "9A5A34", edge: "43220F")
        gear(0.42, 0.24, 0.17, teeth: 10, turn: 0, "D0A25C", edge: "5E3A18")
        // Riveted rim.
        circle(0, 0, 0.965, "8A5A2B", width: 0.07)
        for i in 0..<24 {
            let a = (CGFloat(i) + 0.5) * .pi / 12
            disc(cos(a) * 0.965, sin(a) * 0.965, 0.016, "E8BE78")
        }
    }

    private mutating func space() {
        gradient(["0A0E24", "1A1240", "070A1A"])
        glow(-0.35, 0.3, 0.75, "7A3CFF", 0.45)
        glow(0.4, -0.35, 0.7, "FF3D9A", 0.28)
        glow(0.1, 0.05, 0.5, "2AA8FF", 0.25)
        stars(260)
        for (x, y) in [(-0.5, 0.05), (0.42, 0.42), (-0.1, -0.52)] as [(CGFloat, CGFloat)] { star(x, y, 0.045, "FFFFFF", points: 4, inner: 0.16) }
        // Ringed planet: back of the ring, globe, front of the ring.
        at(0.2, -0.16, angle: 0.4) { b in
            b.ctx.setStrokeColor(b.color("E9C9A0", 0.85))
            b.ctx.setLineWidth(0.03)
            let ring = CGRect(x: -0.4, y: -0.09, width: 0.8, height: 0.18)
            b.ctx.strokeEllipse(in: ring)
            b.disc(0, 0, 0.21, "D9814E")
            b.ctx.saveGState()
            b.ctx.addEllipse(in: CGRect(x: -0.21, y: -0.21, width: 0.42, height: 0.42))
            b.ctx.clip()
            for (y, h, c) in [(0.08, 0.05, "F0A66C"), (-0.02, 0.04, "B9603A"), (-0.13, 0.06, "F0A66C")] as [(CGFloat, CGFloat, String)] { b.rect(-0.3, y, 0.6, h, c) }
            b.glow(0.16, -0.1, 0.36, "1A0A2A", 0.75)
            b.ctx.restoreGState()
            b.ctx.saveGState()
            b.ctx.clip(to: CGRect(x: -0.5, y: -0.2, width: 1, height: 0.2))
            b.ctx.setStrokeColor(b.color("FFE2BC"))
            b.ctx.setLineWidth(0.03)
            b.ctx.strokeEllipse(in: ring)
            b.ctx.restoreGState()
        }
        disc(-0.4, -0.25, 0.07, "8FA3C8")
        disc(-0.42, -0.235, 0.016, "6B7FA6")
        disc(-0.375, -0.275, 0.011, "6B7FA6")
    }

    private func futuristic() {
        gradient(["12062E", "4A1070", "E0318C"], from: 1, to: -0.12)
        // Sun cut by ever thicker stripes.
        ctx.saveGState()
        ctx.addEllipse(in: CGRect(x: -0.4, y: -0.2, width: 0.8, height: 0.8))
        ctx.clip()
        gradient(["FFE066", "FF7A4D", "FF2E93"], from: 0.6, to: -0.2)
        for i in 0..<6 { rect(-0.5, 0.2 - CGFloat(i) * 0.075, 1, 0.012 + CGFloat(i) * 0.006, "8A1A74") }
        ctx.restoreGState()
        // Grid running to the horizon.
        rect(-1, -1, 2, 0.88, "14052E")
        glow(0, -0.12, 0.9, "FF2E93", 0.35)
        rect(-1, -1, 2, 0.86, "14052E", 0.55)
        for i in -14...14 { line([(CGFloat(i) * 0.07, -0.12), (CGFloat(i) * 0.5, -1)], "19D8FF", 0.6, width: 0.006) }
        for i in 0..<9 {
            let k = CGFloat(i) / 9
            line([(-1, -0.12 - 0.88 * k * k), (1, -0.12 - 0.88 * k * k)], "19D8FF", 0.7, width: 0.007)
        }
    }

    private mutating func nature() {
        gradient(["8FD0F5", "D8F1FF"], from: 1, to: -0.1)
        glow(0.35, 0.38, 0.5, "FFF3B0", 0.9)
        disc(0.35, 0.38, 0.13, "FFD84D")
        cloud(-0.35, 0.42, 0.2, "FFFFFF", 0.95)
        cloud(0.02, 0.62, 0.15, "FFFFFF", 0.8)
        hills(0.0, 0.1, "A9D98A", waves: 3)
        hills(-0.18, 0.09, "8CCB6B", waves: 4)
        hills(-0.36, 0.06, "74BB55", waves: 3)
        // A round tree on the second hill.
        rect(-0.33, -0.22, 0.045, 0.2, "8A5A33")
        for (x, y, r) in [(-0.4, 0.04, 0.11), (-0.22, 0.04, 0.11), (-0.31, 0.13, 0.13)] as [(CGFloat, CGFloat, CGFloat)] { disc(x, y, r, "4E9A3E") }
        for _ in 0..<46 {
            let x = random(-0.95...0.95), y = random(-0.95 ... -0.42), petal = pick(["FFFFFF", "FF8FB3", "FFD84D", "C9A0FF"])
            line([(x, y - 0.06), (x, y)], "3F8A34", width: 0.008)
            for i in 0..<5 { disc(x + 0.018 * cos(CGFloat(i) * 1.257), y + 0.018 * sin(CGFloat(i) * 1.257), 0.013, petal) }
            disc(x, y, 0.009, "F2A900")
        }
    }

    private mutating func electronic() {
        gradient(["0E4A30", "08301F"])
        let copper = "4FBF7F"
        // Traces with 45-degree bends, from the chip outwards.
        for side in 0..<4 {
            at(0, 0, angle: CGFloat(side) * .pi / 2) { b in
                for i in -4...4 {
                    let x = CGFloat(i) * 0.055, spread = CGFloat(i) * 0.12
                    let bend = 0.34 + abs(CGFloat(i)) * 0.02, end = b.random(0.62...1.05)
                    b.line([(x, 0.2), (x, bend), (x + spread, bend + abs(spread)), (x + spread, max(end, bend + abs(spread) + 0.04))], copper, 0.75, width: 0.013)
                    b.disc(x + spread, max(end, bend + abs(spread) + 0.04), 0.024, "E0B64C")
                    b.disc(x + spread, max(end, bend + abs(spread) + 0.04), 0.010, "08301F")
                }
            }
        }
        // Chip and its pins.
        for i in -4...4 {
            let p = CGFloat(i) * 0.055
            for (x, y, w, h) in [(p - 0.012, -0.29, 0.024, 0.58), (-0.29, p - 0.012, 0.58, 0.024)] as [(CGFloat, CGFloat, CGFloat, CGFloat)] { rect(x, y, w, h, "C9CED6") }
        }
        rect(-0.25, -0.25, 0.5, 0.5, "15191F")
        rect(-0.22, -0.22, 0.44, 0.44, "1E242C")
        disc(-0.17, 0.17, 0.02, "4A535F")
        // Small components.
        for (x, y, a) in [(-0.42, 0.42, 0.785), (0.44, 0.4, -0.785), (0.42, -0.42, 0.785), (-0.43, -0.42, -0.785)] as [(CGFloat, CGFloat, CGFloat)] {
            at(x, y, angle: a) { b in
                b.rect(-0.07, -0.032, 0.14, 0.064, "D9DDE3")
                b.rect(-0.045, -0.032, 0.09, 0.064, "B5532F")
            }
        }
    }

    private mutating func kawaii() {
        gradient(["FFD1E6", "FFEAF4", "E3E4FF"])
        // Rainbow behind the big cloud.
        for (i, c) in ["FF9FB8", "FFC79A", "FFF0A0", "B4EBB8", "A9D4FF", "D3B8FF"].enumerated() {
            circle(0, -0.16, 0.5 - CGFloat(i) * 0.04, c, width: 0.042)
        }
        rect(-1, -1, 2, 0.8, "F3E6FA")
        cloud(0, -0.2, 0.5, "FFFFFF")
        // Face.
        for x in [-0.12, 0.12] as [CGFloat] {
            oval(x, -0.13, 0.035, 0.045, "5A2A45")
            disc(x + 0.01, -0.115, 0.013, "FFFFFF")
            oval(x * 1.75, -0.2, 0.04, 0.024, "FFA9C6")
        }
        line([(-0.04, -0.18), (-0.02, -0.2), (0, -0.182), (0.02, -0.2), (0.04, -0.18)], "5A2A45", width: 0.012)
        for _ in 0..<26 {
            let a = random(0...6.28), r = random(0.56...0.95), s = random(0.025...0.05), c = pick(["FF9CC2", "FFB8D4", "C9B0FF", "FFD98A"])
            let hearts = random() > 0.45
            at(cos(a) * r, sin(a) * r, scale: s, angle: random(-0.4...0.4)) { b in hearts ? b.heart(c) : b.star(0, 0, 1, c, inner: 0.5) }
        }
    }

    private mutating func desert() {
        gradient(["F79A4B", "FFC978", "FFE7B5"], from: 1, to: -0.15)
        disc(-0.22, 0.2, 0.24, "FFF0C0", 0.45)
        disc(-0.22, 0.2, 0.17, "FFF8DE")
        // Buttes on the horizon.
        shape([(0.12, -0.2), (0.18, 0.1), (0.42, 0.1), (0.5, -0.2)], "D9824A")
        shape([(0.46, -0.2), (0.52, 0), (0.7, 0), (0.78, -0.2)], "E09358")
        hills(-0.14, 0.06, "F0B465", waves: 3)
        hills(-0.3, 0.08, "E39F50", waves: 2.4)
        hills(-0.5, 0.07, "D28A3F", waves: 3)
        // Cactuses.
        for (x, y, s) in [(-0.34, -0.3, 1), (0.34, -0.42, 0.7)] as [(CGFloat, CGFloat, CGFloat)] {
            at(x, y, scale: s) { b in
                let green = "4B7A3F"
                b.line([(0, -0.12), (0, 0.24)], green, width: 0.07)
                b.line([(0, 0.02), (-0.12, 0.02), (-0.12, 0.14)], green, width: 0.05)
                b.line([(0, 0.07), (0.12, 0.07), (0.12, 0.18)], green, width: 0.05)
                b.line([(0, -0.12), (0, 0.24)], "6C9C57", width: 0.014)
            }
        }
    }

    private mutating func ice() {
        gradient(["BFE4F7", "E9F8FF"], from: 1, to: -0.1)
        // Faceted icebergs, lit from the left.
        for (x, y, s) in [(0.36, -0.16, 0.7), (-0.2, -0.16, 1)] as [(CGFloat, CGFloat, CGFloat)] {
            at(x, y, scale: s) { b in
                b.shape([(-0.36, 0), (-0.24, 0.3), (-0.08, 0.5), (0.02, 0)], "FFFFFF")
                b.shape([(-0.08, 0.5), (0.1, 0.34), (0.16, 0), (0.02, 0)], "A6D8F0")
                b.shape([(0.1, 0.34), (0.26, 0.2), (0.38, 0), (0.16, 0)], "7CC1E4")
                b.shape([(-0.36, 0), (0.38, 0), (0.2, -0.22), (-0.12, -0.28)], "5FAFD8", 0.5)
            }
        }
        gradient(["8FCBE8", "4E9FCB"], from: -0.16, to: -1)
        for (x, y, s) in [(0.36, -0.16, 0.7), (-0.2, -0.16, 1)] as [(CGFloat, CGFloat, CGFloat)] {
            shape([(x - 0.36 * s, y), (x + 0.38 * s, y), (x + 0.2 * s, y - 0.26 * s), (x - 0.12 * s, y - 0.36 * s)], "D8F1FC", 0.45)
        }
        for _ in 0..<14 { let y = random(-0.95 ... -0.2), x = random(-0.9...0.8); line([(x, y), (x + random(0.06...0.2), y)], "FFFFFF", 0.5, width: 0.01) }
        for _ in 0..<30 {
            let a = random(0.03...0.07)
            at(random(-1...1), random(-0.1...1), scale: a, angle: random(0...1)) { b in b.snowflake("5FAFD8", 0.75) }
        }
    }

    private mutating func christmas() {
        gradient(["7A1220", "4E0A14"])
        glow(0, 0.05, 0.7, "FFB347", 0.35)
        for _ in 0..<26 {
            at(random(-1...1), random(-0.4...1), scale: random(0.02...0.05), angle: random(0...1)) { b in b.snowflake("FFE9E0", 0.55) }
        }
        fir(0, -0.42, 0.86, "1F6B3A")
        fir(0, -0.42, 0.8, "2C8549")
        star(0, 0.46, 0.085, "FFD75E")
        // Garlands and baubles.
        for (y, w) in [(-0.33, 0.17), (-0.15, 0.14), (0.03, 0.1), (0.19, 0.06)] as [(CGFloat, CGFloat)] {
            line([(-w, y + 0.03), (-w * 0.3, y - 0.01), (w * 0.4, y), (w, y + 0.05)], "FFE08A", 0.9, width: 0.011)
            for (k, c) in [(-0.8, "FF4D5E"), (0.05, "6EC6FF"), (0.8, "FFC83D")] as [(CGFloat, String)] { disc(k * w, y - 0.02, 0.026, c) }
        }
        hills(-0.5, 0.03, "FFF6F0", waves: 3)
        // Presents.
        for (x, c, r) in [(-0.27, "3A7BD5", "FFE08A"), (0.17, "D8334A", "FFFFFF")] as [(CGFloat, String, String)] {
            rect(x, -0.54, 0.15, 0.13, c)
            rect(x + 0.06, -0.54, 0.03, 0.13, r)
            line([(x + 0.03, -0.38), (x + 0.075, -0.41), (x + 0.12, -0.38)], r, width: 0.018)
        }
    }

    private mutating func forest() {
        gradient(["8FB59A", "D9E4C0", "6D9078"])
        glow(0.12, 0.25, 0.55, "FFF6C8", 0.85)
        // Rows of firs, darker towards the front, with mist between them.
        for (row, c) in ["7FA58C", "557F68", "2F5C46", "173B2A"].enumerated() {
            let k = CGFloat(row), ground = 0.02 - k * 0.2
            var x: CGFloat = -1.05
            while x < 1.05 {
                fir(x, ground, random(0.26...0.42) + k * 0.05, c)
                x += random(0.07...0.13) + k * 0.025
            }
            rect(-1, -1, 2, ground + 1.01, c)
            if row < 3 { glow(random(-0.4...0.4), ground - 0.05, 0.6, "EAF2DC", 0.22) }
        }
        // Birds.
        for (x, y) in [(-0.3, 0.45), (-0.2, 0.5), (-0.36, 0.52)] as [(CGFloat, CGFloat)] {
            line([(x - 0.035, y + 0.018), (x, y), (x + 0.035, y + 0.018)], "28493A", width: 0.009)
        }
    }

    private mutating func city() {
        gradient(["0E1230", "2B2A5E", "8A4A7A", "F08A5D"], from: 1, to: -0.25)
        stars(70, above: 0.1)
        // Crescent: everything but a second, shifted disc.
        ctx.saveGState()
        ctx.addRect(CGRect(x: -1, y: -1, width: 2, height: 2))
        ctx.addEllipse(in: CGRect(x: -0.355, y: 0.285, width: 0.21, height: 0.21))
        ctx.clip(using: .evenOdd)
        disc(-0.3, 0.36, 0.12, "FFF1C9")
        ctx.restoreGState()
        for (row, c) in ["3A3568", "1D1F44", "0D1028"].enumerated() {
            let k = CGFloat(row)
            var x: CGFloat = -1.02
            while x < 1 {
                let w = random(0.09...0.19), top = random(0.02...0.34) - k * 0.2
                rect(x, -1, w, top + 1, c)
                if random() > 0.65 { rect(x + w / 2 - 0.005, top, 0.01, 0.1, c) }
                if row > 0 {
                    var wy = top - 0.045
                    while wy > -0.95 {
                        for i in 0..<Int((w - 0.02) / 0.032) where random() > 0.5 {
                            rect(x + 0.015 + CGFloat(i) * 0.032, wy, 0.017, 0.022, pick(["FFD98A", "FFC05C", "FFEFC2", "9AD8FF"]), 0.9)
                        }
                        wy -= 0.045
                    }
                }
                x += w + random(0...0.02)
            }
        }
    }

    private mutating func storm() {
        gradient(["161C26", "35404F", "57636F"], from: 1, to: -0.6)
        glow(0.05, 0.2, 0.7, "A9BFFF", 0.4)
        for _ in 0..<9 { cloud(random(-0.9...0.9), random(0.4...0.95), random(0.25...0.45), pick(["2A333F", "3A4553", "222A35"]), 0.9) }
        bolt([(0.08, 0.36), (-0.04, 0.12), (0.06, 0.1), (-0.1, -0.16), (0.0, -0.18), (-0.14, -0.5)])
        bolt([(0.06, 0.1), (0.2, -0.04), (0.17, -0.12), (0.28, -0.26)])
        bolt([(-0.42, 0.4), (-0.5, 0.18), (-0.43, 0.16), (-0.54, -0.1)])
        for _ in 0..<130 {
            let x = random(-1...1), y = random(-1...0.4), l = random(0.05...0.12)
            line([(x, y), (x - l * 0.35, y - l)], "C6D6EA", 0.38, width: 0.006)
        }
        // Heavy sea.
        hills(-0.52, 0.05, "24313F", waves: 7)
        hills(-0.64, 0.05, "1A2430", waves: 6)
    }

    private mutating func ocean() {
        gradient(["1FA6C9", "0B6A94", "04293F"])
        for (x, w) in [(-0.6, 0.16), (-0.2, 0.22), (0.25, 0.16), (0.6, 0.2)] as [(CGFloat, CGFloat)] {
            shape([(x * 0.6, 1.05), (x * 0.6 + w * 0.4, 1.05), (x + w, -0.7), (x - w * 0.4, -0.7)], "BFF2FF", 0.12)
        }
        hills(-0.56, 0.05, "0A4560", waves: 4)
        hills(-0.7, 0.05, "B39A66", waves: 3)
        for (x, c) in [(-0.5, "2F9E6E"), (-0.4, "24805A"), (0.42, "2F9E6E"), (0.52, "24805A"), (-0.08, "24805A")] as [(CGFloat, String)] {
            let h = random(0.28...0.5), phase = random(0...6)
            line((0...14).map { i in let k = CGFloat(i) / 14; return (x + 0.03 * sin(k * 9 + phase), -0.72 + h * k) }, c, width: 0.03)
        }
        for (x, y, s, c, d) in [(-0.24, 0.14, 0.13, "FFB03A", 1), (0.27, 0.3, 0.09, "FF6F61", -1), (0.2, -0.2, 0.11, "FFE066", -1), (-0.36, -0.22, 0.07, "FF9ACB", 1)] as [(CGFloat, CGFloat, CGFloat, String, CGFloat)] {
            at(x, y, scale: s) { b in
                b.shape([(-0.75 * d, 0), (-1.35 * d, 0.5), (-1.35 * d, -0.5)], c)
                b.shape([(-0.2, 0.4), (0.1 * d, 0.85), (0.35, 0.35)], c)
                b.oval(0, 0, 1, 0.55, c)
                b.rect(-0.12, -0.5, 0.17, 1, "FFFFFF", 0.65)
                b.disc(0.6 * d, 0.12, 0.13, "FFFFFF")
                b.disc(0.64 * d, 0.12, 0.07, "10222E")
            }
        }
        for _ in 0..<34 { circle(random(-0.9...0.9), random(-0.6...0.9), random(0.008...0.028), "D8F7FF", 0.6, width: 0.006) }
    }

    private mutating func aurora() {
        gradient(["060F22", "0C2A3E", "14485A"], from: 1, to: -0.4)
        stars(170, above: -0.3)
        // Curtains: thin vertical strokes hanging from a wave.
        for (y, phase, low, high) in [(0.02, 0.4, "38F5A5", "2C7DFF"), (0.2, 2.2, "7CFFB2", "B05CFF")] as [(CGFloat, CGFloat, String, String)] {
            for i in 0...200 {
                let x = -1 + CGFloat(i) / 100
                let foot = y + 0.12 * sin(x * 3.2 + phase) + 0.05 * sin(x * 7 + phase)
                let h = 0.4 + 0.12 * sin(x * 11 + phase * 3)
                let g = CGGradient(colorsSpace: ctx.colorSpace, colors: [color(low, 0.62), color(high, 0.28), color(high, 0)] as CFArray, locations: [0, 0.45, 1])!
                ctx.saveGState()
                ctx.clip(to: CGRect(x: x, y: foot, width: 0.0102, height: h))
                ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: foot), end: CGPoint(x: 0, y: foot + h), options: [])
                ctx.restoreGState()
            }
        }
        peaks(-0.34, 0.3, "0E2A3A", count: 11)
        peaks(-0.52, 0.24, "071722", count: 9)
        // Cabin with a lit window.
        rect(0.08, -0.5, 0.18, 0.11, "1E130C")
        shape([(0.04, -0.39), (0.17, -0.27), (0.3, -0.39)], "E6F4F8")
        rect(0.14, -0.47, 0.05, 0.05, "FFD37A")
        rect(-1, -1, 2, 0.5, "CFE6EE", 0.9)
        rect(-1, -1, 2, 0.46, "7FA9BC", 0.8)
    }

    private mutating func volcano() {
        gradient(["180605", "4A120A", "A8321A"], from: 1, to: -0.5)
        for _ in 0..<7 { cloud(random(-0.35...0.35), random(0.42...0.95), random(0.2...0.4), pick(["3A1C18", "2A1310", "4C2620"]), 0.8) }
        glow(0, 0.2, 0.55, "FF6A1F", 0.75)
        // Fountain, cone, then lava streams.
        for _ in 0..<60 {
            let a = random(-0.75...0.75), r = random(0.03...0.4)
            disc(sin(a) * r, 0.16 + cos(a) * r, random(0.005...0.018), pick(["FFD75E", "FF9A2E", "FF5A1F"]))
        }
        shape([(-0.85, -0.62), (-0.32, -0.08), (-0.12, 0.17), (0.12, 0.17), (0.34, -0.1), (0.85, -0.62)], "2C1512")
        shape([(0.12, 0.17), (0.34, -0.1), (0.85, -0.62), (0.2, -0.62), (0.05, 0.02)], "1D0D0B")
        shape([(-0.12, 0.17), (0.12, 0.17), (0.06, 0.12), (-0.05, 0.1)], "FFB03A")
        for (points, w) in [([(-0.02, 0.14), (-0.06, 0), (0.02, -0.14), (-0.06, -0.32), (0.0, -0.62)], 0.05),
                            ([(0.06, 0.14), (0.13, -0.02), (0.12, -0.16), (0.28, -0.36), (0.34, -0.62)], 0.032),
                            ([(-0.09, 0.14), (-0.2, -0.06), (-0.22, -0.22), (-0.38, -0.42), (-0.42, -0.62)], 0.028)] as [([(CGFloat, CGFloat)], CGFloat)] {
            line(points, "FF4A17", width: w)
            line(points, "FFC04A", width: w * 0.4)
        }
        rect(-1, -1, 2, 0.4, "FF5A1F")
        hills(-0.66, 0.03, "1A0B09", waves: 8)
        for _ in 0..<50 { disc(random(-0.9...0.9), random(-0.6...0.8), random(0.003...0.009), "FFB04A", random(0.4...0.9)) }
    }

    private mutating func autumn() {
        gradient(["FCE9C4", "F7CF94"])
        glow(0.1, 0.2, 0.8, "FFFDF0", 0.8)
        hills(-0.42, 0.05, "E5AE66", waves: 3)
        hills(-0.58, 0.05, "D08F48", waves: 4)
        // Bare tree with a round crown of colored leaves.
        shape([(-0.06, -0.52), (-0.025, 0), (0.025, 0), (0.07, -0.52)], "6B4226")
        for (x, y) in [(-0.22, 0.16), (0.24, 0.18), (-0.08, 0.28), (0.1, 0.3)] as [(CGFloat, CGFloat)] { line([(0, -0.1), (x * 0.4, 0.02), (x, y)], "6B4226", width: 0.024) }
        let tints = ["D9481C", "EE8A24", "F3B02F", "B9361A", "C96A1E"]
        for _ in 0..<130 {
            let a = random(0...6.28), r = random(0...1).squareRoot() * 0.36
            at(cos(a) * r * 1.1, 0.22 + sin(a) * r * 0.8, scale: random(0.03...0.055), angle: random(0...6.28)) { b in b.leaf(b.pick(tints), vein: "8A3A14") }
        }
        for _ in 0..<44 {
            at(random(-0.95...0.95), random(-0.95...0.95), scale: random(0.035...0.065), angle: random(0...6.28)) { b in b.leaf(b.pick(tints), vein: "8A3A14") }
        }
    }

    private mutating func sakura() {
        gradient(["BFDDF2", "F8E4EE", "FDEFF4"], from: 1, to: -0.2)
        // Snow-capped volcano and its lake.
        shape([(-0.75, -0.24), (-0.14, 0.2), (0.1, 0.2), (0.72, -0.24)], "8FA6CC")
        shape([(-0.29, 0.092), (-0.14, 0.2), (0.1, 0.2), (0.25, 0.093), (0.15, 0.12), (0.08, 0.05), (0.0, 0.12), (-0.08, 0.04), (-0.17, 0.12)], "FFFFFF")
        gradient(["B7D3EA", "E9D9E8"], from: -0.24, to: -1)
        shape([(-0.75, -0.24), (-0.14, -0.5), (0.1, -0.5), (0.72, -0.24)], "8FA6CC", 0.35)
        // Branches from both sides.
        let bark = "6A4038"
        line([(1, 0.62), (0.7, 0.5), (0.42, 0.46), (0.16, 0.5)], bark, width: 0.035)
        line([(0.62, 0.48), (0.42, 0.3), (0.3, 0.26)], bark, width: 0.02)
        line([(-1, -0.5), (-0.7, -0.42), (-0.4, -0.46)], bark, width: 0.028)
        line([(-0.72, -0.42), (-0.52, -0.28)], bark, width: 0.016)
        for (x, y) in [(0.9, 0.6), (0.74, 0.54), (0.6, 0.44), (0.48, 0.5), (0.36, 0.43), (0.24, 0.52), (0.15, 0.48), (0.46, 0.33), (0.34, 0.29), (0.27, 0.23),
                       (0.68, 0.64), (-0.84, -0.44), (-0.68, -0.36), (-0.55, -0.27), (-0.56, -0.47), (-0.42, -0.42), (-0.36, -0.5)] as [(CGFloat, CGFloat)] {
            at(x + random(-0.02...0.02), y + random(-0.02...0.02), scale: random(0.05...0.075), angle: random(0...6)) { b in
                b.blossom(b.pick(["FFB3CC", "FFC9DB", "FF9DBE"]), heart: "D94F83")
            }
        }
        for _ in 0..<36 {
            let x = random(-0.95...0.95), y = random(-0.95...0.8)
            at(x, y, angle: random(0...6)) { b in b.oval(0, 0, 0.022, 0.012, "FF9DBE", 0.85) }
        }
    }

    private mutating func halloween() {
        gradient(["140A28", "3A1B5C", "7A2E5E"], from: 1, to: -0.5)
        stars(80, above: -0.1)
        glow(0.08, 0.14, 0.62, "FF9A3D", 0.45)
        disc(0.08, 0.14, 0.31, "FFB347")
        for (x, y, r) in [(-0.04, 0.24, 0.05), (0.2, 0.06, 0.065), (0.1, 0.3, 0.03), (-0.06, 0.02, 0.035)] as [(CGFloat, CGFloat, CGFloat)] { disc(x, y, r, "E8942F") }
        hills(-0.38, 0.06, "1C0E30", waves: 3)
        // Haunted house in front of the moon.
        let wall = "120822"
        rect(-0.04, -0.4, 0.26, 0.34, wall)
        shape([(-0.09, -0.07), (0.09, 0.12), (0.27, -0.07)], wall)
        rect(0.16, -0.4, 0.12, 0.5, wall)
        shape([(0.13, 0.09), (0.22, 0.3), (0.31, 0.09)], wall)
        for (x, y) in [(0.01, -0.2), (0.09, -0.2), (0.2, -0.02), (0.2, -0.2)] as [(CGFloat, CGFloat)] { rect(x, y, 0.036, 0.06, "FFD24A") }
        hills(-0.5, 0.04, "0C0618", waves: 4)
        for (x, y, s, a) in [(-0.34, 0.36, 0.11, 0.2), (-0.16, 0.5, 0.07, -0.2), (0.42, 0.42, 0.09, -0.15), (-0.48, 0.12, 0.07, 0.1)] as [(CGFloat, CGFloat, CGFloat, CGFloat)] {
            at(x, y, scale: s, angle: a) { b in b.bat("0C0618") }
        }
        // Pumpkin.
        at(-0.27, -0.42, scale: 0.15) { b in
            b.rect(-0.1, 0.6, 0.2, 0.35, "4E7A2E")
            for (x, w, c) in [(-0.55, 0.5, "D9661A"), (0.55, 0.5, "D9661A"), (0, 0.6, "F07E22")] as [(CGFloat, CGFloat, String)] { b.oval(x, 0, w, 0.72, c) }
            for x in [-0.4, 0.4] as [CGFloat] { b.shape([(x - 0.2, 0.05), (x, 0.38), (x + 0.2, 0.05)], "FFE27A") }
            b.shape([(-0.62, -0.12), (-0.3, -0.25), (-0.15, -0.12), (0.15, -0.25), (0.3, -0.12), (0.62, -0.12), (0.3, -0.5), (-0.3, -0.5)], "FFE27A")
        }
    }

    private func zen() {
        gradient(["F3ECDF", "E4D9C5"])
        // Straight furrows, then circular ones around each stone.
        for i in -26...26 {
            let y = CGFloat(i) * 0.04
            line([(-1, y), (1, y)], "C9BCA3", 0.75, width: 0.008)
        }
        for (x, y, r) in [(-0.2, -0.14, 0.42), (0.3, 0.2, 0.3)] as [(CGFloat, CGFloat, CGFloat)] {
            disc(x, y, r, "ECE3D2")
            for i in 0..<Int(r / 0.04) { circle(x, y, r - CGFloat(i) * 0.04, "C2B498", 0.9, width: 0.009) }
        }
        for (x, y, rx, ry, c, top) in [(-0.22, -0.15, 0.17, 0.115, "5B5A56", "7D7C77"), (-0.06, -0.2, 0.09, 0.065, "6E6A62", "918D84"),
                                       (0.3, 0.2, 0.11, 0.08, "56605A", "7B877F")] as [(CGFloat, CGFloat, CGFloat, CGFloat, String, String)] {
            oval(x + 0.02, y - 0.025, rx, ry, "8F8369", 0.5)
            oval(x, y, rx, ry, c)
            oval(x - rx * 0.2, y + ry * 0.3, rx * 0.6, ry * 0.45, top, 0.8)
        }
        // Moss at the foot of the big stone.
        for (x, y, r) in [(-0.36, -0.2, 0.035), (-0.32, -0.235, 0.045), (-0.25, -0.25, 0.035)] as [(CGFloat, CGFloat, CGFloat)] { disc(x, y, r, "7E9A54") }
    }

    private func blueprint() {
        gradient(["17498A", "0E3568"])
        for i in -20...20 {
            let p = CGFloat(i) * 0.05, strong = i % 4 == 0
            line([(p, -1), (p, 1)], "BFD8FF", strong ? 0.22 : 0.1, width: 0.004)
            line([(-1, p), (1, p)], "BFD8FF", strong ? 0.22 : 0.1, width: 0.004)
        }
        // Escapement of a watch: wheel, axes, dimensions.
        let ink = "DCEAFF"
        let teeth = 15
        for i in 0..<teeth {
            let a = CGFloat(i) * 2 * .pi / CGFloat(teeth), b = a + 0.16, c = a + 2 * .pi / CGFloat(teeth)
            line([(cos(a) * 0.32, sin(a) * 0.32), (cos(b) * 0.4, sin(b) * 0.4), (cos(b + 0.03) * 0.33, sin(b + 0.03) * 0.33), (cos(c) * 0.32, sin(c) * 0.32)], ink, 0.8, width: 0.007)
        }
        for r in [0.27, 0.09, 0.04] as [CGFloat] { circle(0, 0, r, ink, 0.8, width: 0.007) }
        for i in 0..<5 {
            let a = CGFloat(i) * 2 * .pi / 5 + 0.3
            line([(cos(a) * 0.09, sin(a) * 0.09), (cos(a) * 0.27, sin(a) * 0.27)], ink, 0.8, width: 0.012)
        }
        ctx.saveGState()
        ctx.setLineDash(phase: 0, lengths: [0.05, 0.02, 0.01, 0.02])
        line([(-0.55, 0), (0.55, 0)], ink, 0.55, width: 0.005)
        line([(0, -0.55), (0, 0.55)], ink, 0.55, width: 0.005)
        circle(0, 0, 0.47, ink, 0.45, width: 0.005)
        ctx.restoreGState()
        line([(-0.4, -0.1), (-0.4, -0.54)], ink, 0.6, width: 0.004)
        line([(0.4, -0.1), (0.4, -0.54)], ink, 0.6, width: 0.004)
        line([(-0.4, -0.51), (0.4, -0.51)], ink, 0.7, width: 0.005)
        shape([(-0.4, -0.51), (-0.35, -0.495), (-0.35, -0.525)], ink, 0.8)
        shape([(0.4, -0.51), (0.35, -0.495), (0.35, -0.525)], ink, 0.8)
    }
}
