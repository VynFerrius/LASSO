import AppKit
import CoreGraphics

/// The LASSO mark, drawn entirely in code so the app icon, the menu bar
/// glyph and the README logo all come from one source of truth.
///
/// Concept: a camera-style capture frame (four rounded corner brackets)
/// with a sparkle inside: capture a region and ask AI about it. White on a
/// graphite tile.
public enum LogoArtwork {
    // MARK: Design space (1024 × 1024, y grows downwards)

    static let canvas: CGFloat = 1024
    static let frameRect = CGRect(x: 272, y: 272, width: 480, height: 480)
    static let cornerLength: CGFloat = 140
    static let cornerRadius: CGFloat = 70
    static let frameWidth: CGFloat = 48
    static let mainSparkle = (center: CGPoint(x: 490, y: 535), radius: CGFloat(130))
    static let smallSparkle = (center: CGPoint(x: 592, y: 433), radius: CGFloat(56))

    /// Four rounded corner brackets around `rect`.
    static func framePath(_ rect: CGRect = frameRect, length: CGFloat = cornerLength, radius: CGFloat = cornerRadius) -> CGPath {
        let r = rect, L = length
        let p = CGMutablePath()
        let corners: [(start: CGPoint, corner: CGPoint, end: CGPoint)] = [
            (CGPoint(x: r.minX, y: r.minY + L), CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.minX + L, y: r.minY)),
            (CGPoint(x: r.maxX - L, y: r.minY), CGPoint(x: r.maxX, y: r.minY), CGPoint(x: r.maxX, y: r.minY + L)),
            (CGPoint(x: r.maxX, y: r.maxY - L), CGPoint(x: r.maxX, y: r.maxY), CGPoint(x: r.maxX - L, y: r.maxY)),
            (CGPoint(x: r.minX + L, y: r.maxY), CGPoint(x: r.minX, y: r.maxY), CGPoint(x: r.minX, y: r.maxY - L)),
        ]
        for c in corners {
            p.move(to: c.start)
            p.addArc(tangent1End: c.corner, tangent2End: c.end, radius: radius)
            p.addLine(to: c.end)
        }
        return p
    }

    /// Four-pointed sparkle with concave sides.
    static func sparklePath(center c: CGPoint, radius r: CGFloat) -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: c.x, y: c.y - r))
        p.addQuadCurve(to: CGPoint(x: c.x + r, y: c.y), control: c)
        p.addQuadCurve(to: CGPoint(x: c.x, y: c.y + r), control: c)
        p.addQuadCurve(to: CGPoint(x: c.x - r, y: c.y), control: c)
        p.addQuadCurve(to: CGPoint(x: c.x, y: c.y - r), control: c)
        p.closeSubpath()
        return p
    }

    /// The whole mark as one fillable shape (frame outline + sparkles).
    static func markPath(frameWidth width: CGFloat = frameWidth) -> CGPath {
        let p = CGMutablePath()
        p.addPath(framePath().copy(strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 10))
        p.addPath(sparklePath(center: mainSparkle.center, radius: mainSparkle.radius))
        p.addPath(sparklePath(center: smallSparkle.center, radius: smallSparkle.radius))
        return p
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
        ctx.setFillColor(rgb(0x17171A))
        ctx.fillPath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(tilePath)
        ctx.clip()
        ctx.drawLinearGradient(
            gradient([rgb(0x2A2A2E), rgb(0x111113)], [0, 1]),
            start: CGPoint(x: 512, y: 100), end: CGPoint(x: 512, y: 924), options: []
        )
        ctx.addPath(markPath())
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
            // Fit the mark (frame plus stroke) into the glyph.
            let box = frameRect.insetBy(dx: -40, dy: -40)
            let scale = min(rect.width / box.width, rect.height / box.height)
            ctx.translateBy(x: (rect.width - box.width * scale) / 2, y: (rect.height - box.height * scale) / 2)
            ctx.scaleBy(x: scale, y: scale)
            ctx.translateBy(x: -box.minX, y: -box.minY)
            ctx.setFillColor(NSColor.black.cgColor)
            // A bolder frame so it stays legible at 18 pt.
            ctx.addPath(markPath(frameWidth: 60))
            ctx.fillPath()
            return true
        }
        image.isTemplate = true
        return image
    }
}
