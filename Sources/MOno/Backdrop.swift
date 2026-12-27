import AppKit

/// Illustrated themes: a picture drawn behind the dial, with matching colors,
/// font and hand.
enum Backdrop: String, CaseIterable, Identifiable {
    case steampunk, space, futuristic, nature, electronic, kawaii
    case desert, ice, christmas, forest, city, storm
    case ocean, aurora, volcano, autumn, sakura, halloween, zen, blueprint

    var id: String { rawValue }
    var label: String { L("backdrop.\(rawValue)") }

    struct Look {
        /// Dominant color, also used by the Pomodoro block.
        var base: String
        var text: String
        var hand: String
        var shape: HandShape
        var font: String
        /// Opacity of the veil laid under the numerals, to keep them readable.
        var veil: CGFloat
    }

    var look: Look {
        switch self {
        case .steampunk: Look(base: "2B1A0F", text: "F6E0B0", hand: "FFC45A", shape: .skeleton, font: "Copperplate", veil: 0.62)
        case .space: Look(base: "0A0E24", text: "EAF0FF", hand: "7DF9FF", shape: .reticle, font: "@mono", veil: 0.35)
        case .futuristic: Look(base: "1C0A3C", text: "FBEFFF", hand: "19F0FF", shape: .neon, font: "Futura", veil: 0.55)
        case .nature: Look(base: "E9F6DC", text: "1D3A1A", hand: "C2410C", shape: .leaf, font: "@rounded", veil: 0.55)
        case .electronic: Look(base: "08301F", text: "E9FBDD", hand: "FFCF5C", shape: .circuit, font: "@mono", veil: 0.5)
        case .kawaii: Look(base: "FFE4EF", text: "8A2458", hand: "F0438A", shape: .drop, font: "@rounded", veil: 0.45)
        case .desert: Look(base: "FBE0B0", text: "4A220E", hand: "A32A12", shape: .sword, font: "Avenir Next", veil: 0.5)
        case .ice: Look(base: "E4F5FC", text: "0D3752", hand: "0A6FB0", shape: .blade, font: "Avenir Next", veil: 0.5)
        case .christmas: Look(base: "5C0D18", text: "FFF4DE", hand: "FFD166", shape: .arrow, font: "@serif", veil: 0.7)
        case .forest: Look(base: "10291C", text: "EDF6E4", hand: "FFB84D", shape: .leaf, font: "@serif", veil: 0.6)
        case .city: Look(base: "131832", text: "FBF4DC", hand: "FFC857", shape: .baton, font: "Futura", veil: 0.55)
        case .storm: Look(base: "1B222D", text: "F0F4F8", hand: "FFE45C", shape: .blade, font: "@default", veil: 0.5)
        case .ocean: Look(base: "053049", text: "E8FBFF", hand: "FF9A6E", shape: .drop, font: "@rounded", veil: 0.55)
        case .aurora: Look(base: "081828", text: "EBFFF7", hand: "7CFFCB", shape: .comet, font: "Avenir Next", veil: 0.45)
        case .volcano: Look(base: "260B08", text: "FFE8D8", hand: "FFE45C", shape: .chevrons, font: "@default", veil: 0.55)
        case .autumn: Look(base: "FBEBCD", text: "4A220E", hand: "1F5A4C", shape: .leaf, font: "@serif", veil: 0.6)
        case .sakura: Look(base: "FDEBF1", text: "4C2038", hand: "BE2F68", shape: .ring, font: "@serif", veil: 0.5)
        case .halloween: Look(base: "1F1035", text: "FFEBCB", hand: "8CFF5A", shape: .sword, font: "@serif", veil: 0.5)
        case .zen: Look(base: "F1EADC", text: "38322A", hand: "7A3B2E", shape: .dot, font: "@serif", veil: 0.35)
        case .blueprint: Look(base: "103A72", text: "F0F6FF", hand: "FFFFFF", shape: .needle, font: "@mono", veil: 0.4)
        }
    }

    // MARK: Picture

    private static var cached: (backdrop: Backdrop, pixels: Int, image: CGImage)?
    private static var thumbnails: [Backdrop: CGImage] = [:]

    /// Round picture `pixels` wide. The last one is kept: the clock redraws the
    /// same one every few seconds.
    func image(pixels: Int) -> CGImage? {
        if let c = Self.cached, c.backdrop == self, c.pixels == pixels { return c.image }
        guard let image = render(pixels: pixels) else { return nil }
        Self.cached = (self, pixels, image)
        return image
    }

    var thumbnail: CGImage? {
        if let known = Self.thumbnails[self] { return known }
        let image = render(pixels: 128)
        Self.thumbnails[self] = image
        return image
    }

    private func render(pixels: Int) -> CGImage? {
        guard pixels > 0, let ctx = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
                                              space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        // The dial becomes the unit disc.
        let r = CGFloat(pixels) / 2
        ctx.translateBy(x: r, y: r)
        ctx.scaleBy(x: r, y: r)
        ctx.addEllipse(in: CGRect(x: -1, y: -1, width: 2, height: 2))
        ctx.clip()
        let look = look
        var brush = Brush(ctx, seed: UInt64(Self.allCases.firstIndex(of: self)! + 1))
        brush.fill(look.base)
        brush.paint(self)
        // Veil over the ring of ticks and numerals.
        let color = NSColor(hex: look.base)!
        let stops = [(0.42, 0), (0.66, look.veil), (1, look.veil)].map { ($0.0 as CGFloat, color.withAlphaComponent($0.1).cgColor) }
        let gradient = CGGradient(colorsSpace: ctx.colorSpace, colors: stops.map(\.1) as CFArray, locations: stops.map(\.0))!
        ctx.drawRadialGradient(gradient, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 1, options: .drawsAfterEndLocation)
        return ctx.makeImage()
    }
}
