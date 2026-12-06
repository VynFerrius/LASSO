import AppKit
import CoreGraphics

/// The LASSO mark, drawn entirely in code so the app icon, the menu bar
/// glyph and the README logo all come from one source of truth.
///
/// Concept: a single lasso stroke — the selection you draw — in white on a
/// graphite tile.
public enum LogoArtwork {
    // MARK: Design space (1024 × 1024, y grows downwards)

    static let canvas: CGFloat = 1024
    static let loopCenter = CGPoint(x: 512, y: 450)
    static let loopRadii = CGSize(width: 262, height: 188)
    static let loopRotation: CGFloat = -14 * .pi / 180
    static let loopStart: CGFloat = 0.62 * .pi
    static let loopOvershoot: CGFloat = 0.0
    static let tailEnd = CGPoint(x: 650, y: 846)

    static func loopPoint(_ t: CGFloat) -> CGPoint {
        let x = loopRadii.width * cos(t)
        let y = loopRadii.height * sin(t)
        let c = cos(loopRotation), s = sin(loopRotation)
        return CGPoint(x: loopCenter.x + x * c - y * s, y: loopCenter.y + x * s + y * c)
    }

    static func loopTangent(_ t: CGFloat) -> CGVector {
        let dx = -loopRadii.width * sin(t)
        let dy = loopRadii.height * cos(t)
        let c = cos(loopRotation), s = sin(loopRotation)
        let v = CGVector(dx: dx * c - dy * s, dy: dx * s + dy * c)
        let len = hypot(v.dx, v.dy)
        return CGVector(dx: v.dx / len, dy: v.dy / len)
    }

    /// The rope: a tail that sweeps up into the loop, goes all the way round
    /// and overshoots so it crosses itself like a real lasso knot.
    static func lassoPath() -> CGPath {
        let path = CGMutablePath()
        let p0 = loopPoint(loopStart)
        let tan = loopTangent(loopStart)
        path.move(to: tailEnd)
        path.addCurve(
            to: p0,
            control1: CGPoint(x: tailEnd.x - 120, y: tailEnd.y - 70),
            control2: CGPoint(x: p0.x - tan.dx * 170, y: p0.y - tan.dy * 170)
        )
        let steps = 240
        let end = loopStart + 2 * .pi + loopOvershoot
        for i in 1...steps {
            let t = loopStart + (end - loopStart) * CGFloat(i) / CGFloat(steps)
            path.addLine(to: loopPoint(t))
        }
        return path
    }

    // MARK: Colors

    static func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
        CGColor(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: a
        )
    }

    static let space = CGColorSpace(name: CGColorSpace.sRGB)!

    static func gradient(_ colors: [CGColor], _ locations: [CGFloat]) -> CGGradient {
        CGGradient(colorsSpace: space, colors: colors as CFArray, locations: locations)!
    }

    // MARK: App icon

    /// Draws the icon into `ctx`, filling a `size`×`size` square.
    /// Expects a standard (y-up) Core Graphics context.
    public static func drawAppIcon(in ctx: CGContext, size: CGFloat) {
        ctx.saveGState()
        ctx.translateBy(x: 0, y: size)
        ctx.scaleBy(x: size / canvas, y: -size / canvas)

        // Graphite tile on the macOS icon grid (824 inside 1024).
        let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
        let tilePath = CGPath(roundedRect: tile, cornerWidth: 186, cornerHeight: 186, transform: nil)

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: 12), blur: 28, color: rgb(0x000000, 0.30))
        ctx.addPath(tilePath)
        ctx.setFillColor(rgb(0x1C1C1F))
        ctx.fillPath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(tilePath)
        ctx.clip()
        ctx.drawLinearGradient(
            gradient([rgb(0x2C2C30), rgb(0x161618)], [0, 1]),
            start: CGPoint(x: 512, y: 100), end: CGPoint(x: 512, y: 924), options: []
        )
        // The mark: one white lasso stroke.
        ctx.addPath(lassoPath().copy(strokingWithWidth: 62, lineCap: .round, lineJoin: .round, miterLimit: 10))
        ctx.setFillColor(rgb(0xF5F5F7))
        ctx.fillPath()
        ctx.restoreGState()

        // Hairline edge.
        ctx.addPath(CGPath(roundedRect: tile.insetBy(dx: 1.5, dy: 1.5), cornerWidth: 185, cornerHeight: 185, transform: nil))
        ctx.setStrokeColor(rgb(0xFFFFFF, 0.10))
        ctx.setLineWidth(3)
        ctx.strokePath()

        ctx.restoreGState()
    }

    /// Renders the icon at `pixels`×`pixels` and returns PNG data.
    public static func appIconPNG(pixels: Int) -> Data? {
        guard let ctx = CGContext(
            data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        drawAppIcon(in: ctx, size: CGFloat(pixels))
        guard let image = ctx.makeImage() else { return nil }
        return NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
    }

    // MARK: Menu bar glyph

    /// Monochrome template image for the status item (adapts to light/dark).
    public static func menuBarImage(pointSize: CGFloat = 18) -> NSImage {
        let image = NSImage(size: NSSize(width: pointSize, height: pointSize), flipped: true) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            // Fit the lasso (design-space box) into the glyph.
            let box = CGRect(x: 215, y: 230, width: 600, height: 650)
            let scale = min(rect.width / box.width, rect.height / box.height)
            ctx.translateBy(x: (rect.width - box.width * scale) / 2, y: (rect.height - box.height * scale) / 2)
            ctx.scaleBy(x: scale, y: scale)
            ctx.translateBy(x: -box.minX, y: -box.minY)
            ctx.setFillColor(NSColor.black.cgColor)
            ctx.addPath(lassoPath().copy(strokingWithWidth: 80, lineCap: .round, lineJoin: .round, miterLimit: 10))
            ctx.fillPath()
            return true
        }
        image.isTemplate = true
        return image
    }
}
