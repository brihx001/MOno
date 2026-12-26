// Generates the iconset with the same drawing code as the app:
//   swiftc Packaging/Icon/main.swift Sources/MOno/Dial.swift -o <tool> && <tool> <folder.iconset>
import AppKit

let out = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
let style = DialStyle(background: NSColor(srgbRed: 0.98, green: 0.98, blue: 0.97, alpha: 1),
                      text: NSColor(srgbRed: 0.11, green: 0.11, blue: 0.12, alpha: 1),
                      hand: NSColor(srgbRed: 0.90, green: 0.28, blue: 0.18, alpha: 1),
                      font: { .systemFont(ofSize: $0, weight: .semibold) })
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let px = points * scale
        let ctx = CGContext(data: nil, width: px, height: px, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let s = CGFloat(px)
        let tile = CGRect(x: s * 0.1, y: s * 0.1, width: s * 0.8, height: s * 0.8)
        ctx.setFillColor(CGColor(srgbRed: 0.11, green: 0.11, blue: 0.12, alpha: 1))
        ctx.addPath(CGPath(roundedRect: tile, cornerWidth: s * 0.18, cornerHeight: s * 0.18, transform: nil))
        ctx.fillPath()
        Dial.draw(in: tile.insetBy(dx: s * 0.06, dy: s * 0.06), context: ctx, fraction: 10.0 / 24, style: style)
        let png = NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!
        try png.write(to: out.appendingPathComponent("icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"))
    }
}
