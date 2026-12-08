import AppKit
import CoreGraphics

/// The Loupe mark, drawn entirely in code so the app icon, the menu bar
/// glyph and the README logo all come from one source of truth.
///
/// Concept: a glass lens (a jeweller's loupe seen from the front) with a
/// sparkle inside: look closely at a region and ask AI about it. Frosted
/// glass with a specular highlight and a lit rim on a graphite tile.
public enum LogoArtwork {
    // MARK: Design space (1024 × 1024, y grows downwards)

    static let canvas: CGFloat = 1024
    static let lensCenter = CGPoint(x: 512, y: 512)
    static let lensRadius: CGFloat = 270
    static let mainSparkle = (center: CGPoint(x: 500, y: 530), radius: CGFloat(120))
    static let smallSparkle = (center: CGPoint(x: 600, y: 430), radius: CGFloat(48))

    static func circle(_ c: CGPoint, _ r: CGFloat) -> CGPath {
        CGPath(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r), transform: nil)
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

    /// Both sparkles as one fillable shape.
    static func sparklesPath() -> CGPath {
        let p = CGMutablePath()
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
        drawLens(in: ctx)
        ctx.addPath(sparklesPath())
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

    /// Frosted glass disc, curved specular highlight and a rim that is lit
    /// at the top-left and fades towards the bottom-right.
    /// - Parameter withBase: fill the lens with the tile's graphite first, so
    ///   it looks the same on its own (no tile) on any background.
    static func drawLens(in ctx: CGContext, withBase: Bool = false) {
        let c = lensCenter, r = lensRadius
        let topLeft = CGPoint(x: c.x - r, y: c.y - r), bottomRight = CGPoint(x: c.x + r, y: c.y + r)

        ctx.saveGState()
        ctx.addPath(circle(c, r))
        ctx.clip()
        if withBase {
            ctx.drawLinearGradient(gradient([rgb(0x2A2A2E), rgb(0x111113)], [0, 1]),
                                   start: CGPoint(x: c.x, y: c.y - r), end: CGPoint(x: c.x, y: c.y + r), options: [])
        }
        ctx.drawLinearGradient(gradient([rgb(0xFFFFFF, 0.30), rgb(0xFFFFFF, 0.06)], [0, 1]),
                               start: topLeft, end: bottomRight, options: [])
        let highlight = CGMutablePath()
        highlight.addArc(center: c, radius: r - 46, startAngle: .pi * 1.08, endAngle: .pi * 1.42, clockwise: false)
        ctx.addPath(highlight.copy(strokingWithWidth: 26, lineCap: .round, lineJoin: .round, miterLimit: 10))
        ctx.setFillColor(rgb(0xFFFFFF, 0.55))
        ctx.fillPath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(circle(c, r).copy(strokingWithWidth: 10, lineCap: .round, lineJoin: .round, miterLimit: 10))
        ctx.clip()
        ctx.drawLinearGradient(gradient([rgb(0xFFFFFF, 0.95), rgb(0xFFFFFF, 0.25)], [0, 1]),
                               start: topLeft, end: bottomRight, options: [])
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

    // MARK: Logo with name (lens + wordmark)

    public enum LockupStyle {
        /// White name, for dark backgrounds.
        case onDark
        /// Near-black name, for light backgrounds.
        case onLight
    }

    public enum WordmarkLayout {
        /// The lens before the name, as tall as the "l".
        case lensBeside
        /// The lens takes the place of the "o": l◉upe.
        case lensAsO
    }

    /// See-through lens for the wordmark: a rim in the text colour, a soft
    /// frosted vignette towards the edge (whatever is underneath still shows
    /// through), a faint highlight and the sparkles. Works on any background.
    /// Drawn in a y-up context, in pixels.
    static func drawOutlineLens(in ctx: CGContext, center c: CGPoint, diameter d: CGFloat, ink: CGColor, rim: CGFloat) {
        let R = d / 2 - rim / 2          // rim centre line
        let inner = R - rim / 2
        func inkAlpha(_ a: CGFloat) -> CGColor { ink.copy(alpha: a) ?? ink }

        ctx.saveGState()
        ctx.addPath(circle(c, inner))
        ctx.clip()
        // Frost: clear in the middle, gently misted towards the rim.
        let frost = CGGradient(colorsSpace: space, colors: [inkAlpha(0.0), inkAlpha(0.05), inkAlpha(0.20)] as CFArray,
                               locations: [0, 0.55, 1])!
        ctx.drawRadialGradient(frost, startCenter: c, startRadius: 0, endCenter: c, endRadius: inner, options: [])
        // Highlight, upper left.
        let highlight = CGMutablePath()
        highlight.addArc(center: c, radius: inner * 0.80, startAngle: .pi * 0.60, endAngle: .pi * 0.90, clockwise: false)
        ctx.addPath(highlight.copy(strokingWithWidth: rim * 0.55, lineCap: .round, lineJoin: .round, miterLimit: 10))
        ctx.setFillColor(inkAlpha(0.35))
        ctx.fillPath()
        ctx.restoreGState()

        ctx.addPath(circle(c, R).copy(strokingWithWidth: rim, lineCap: .round, lineJoin: .round, miterLimit: 10))
        ctx.setFillColor(ink)
        ctx.fillPath()

        // Sparkles, same placement as the icon (relative to the lens).
        let k = inner / lensRadius
        let p = CGMutablePath()
        p.addPath(sparklePath(center: CGPoint(x: c.x - 12 * k, y: c.y - 18 * k), radius: 120 * k))
        p.addPath(sparklePath(center: CGPoint(x: c.x + 88 * k, y: c.y + 82 * k), radius: 48 * k))
        ctx.addPath(p)
        ctx.setFillColor(ink)
        ctx.fillPath()
    }

    /// Lens (no tile) and the name "loupe" in lowercase SF Pro Display
    /// Regular, on a transparent background.
    public static func wordmarkPNG(fontSize F: CGFloat, style: LockupStyle, layout: WordmarkLayout) -> Data? {
        let font = NSFont.systemFont(ofSize: F, weight: .regular)
        let color: NSColor = style == .onDark ? NSColor(srgbRed: 0.96, green: 0.96, blue: 0.97, alpha: 1)
                                              : NSColor(srgbRed: 0.07, green: 0.07, blue: 0.08, alpha: 1)
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color, .kern: -F * 0.015]
        func line(_ s: String) -> CTLine { CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: attrs)) }
        func width(_ s: String) -> CGFloat { CGFloat(CTLineGetTypographicBounds(line(s), nil, nil, nil)) }

        let ascender = CTLineGetImageBounds(line("l"), nil).maxY   // top of the "l"
        let descender = -font.descender                            // depth of the "p"
        let pad = F * 0.2
        let height = pad + descender + ascender + pad
        let baseline = pad + descender

        // (lens diameter, lens origin x, lens bottom y, text runs)
        var lens: (d: CGFloat, x: CGFloat, y: CGFloat)
        var runs: [(String, CGFloat)]
        var totalWidth: CGFloat
        switch layout {
        case .lensBeside:
            let d = ascender
            let gap = F * 0.16
            lens = (d, pad, baseline)
            runs = [("loupe", pad + d + gap)]
            totalWidth = pad + d + gap + width("loupe") + pad
        case .lensAsO:
            // A touch bigger than the x-height, like the overshoot of a real "o".
            let d = font.xHeight * 1.12
            // Its own slot with the same side bearings an "o" would have.
            let side = F * 0.045
            let xL = pad, xO = pad + width("l") + side, xU = xO + d + side
            lens = (d, xO, baseline - (d - font.xHeight) / 2)
            runs = [("l", xL), ("upe", xU)]
            totalWidth = xU + width("upe") + pad
        }

        let W = Int(totalWidth.rounded(.up)), Hpx = Int(height.rounded(.up))
        guard let ctx = CGContext(
            data: nil, width: W, height: Hpx, bitsPerComponent: 8, bytesPerRow: 0,
            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        let ink = color.usingColorSpace(.sRGB)?.cgColor ?? rgb(0xF5F5F7)
        drawOutlineLens(in: ctx, center: CGPoint(x: lens.x + lens.d / 2, y: lens.y + lens.d / 2),
                        diameter: lens.d, ink: ink, rim: F * 0.052)

        for (text, x) in runs {
            ctx.textPosition = CGPoint(x: x, y: baseline)
            CTLineDraw(line(text), ctx)
        }
        guard let image = ctx.makeImage() else { return nil }
        return NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
    }

    // MARK: Menu bar glyph

    /// Monochrome template image for the status item (adapts to light/dark).
    public static func menuBarImage(pointSize: CGFloat = 18) -> NSImage {
        let image = NSImage(size: NSSize(width: pointSize, height: pointSize), flipped: true) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            // Fit the lens (plus its rim) into the glyph.
            let box = circle(lensCenter, lensRadius).boundingBox.insetBy(dx: -40, dy: -40)
            let scale = min(rect.width / box.width, rect.height / box.height)
            ctx.translateBy(x: (rect.width - box.width * scale) / 2, y: (rect.height - box.height * scale) / 2)
            ctx.scaleBy(x: scale, y: scale)
            ctx.translateBy(x: -box.minX, y: -box.minY)
            // Same glass lens as the app icon, in one colour: the shading
            // is done with transparency (template images keep alpha).
            let c = lensCenter, r = lensRadius
            let black = { (a: CGFloat) in CGColor(gray: 0, alpha: a) }
            ctx.saveGState()
            ctx.addPath(circle(c, r))
            ctx.clip()
            ctx.drawLinearGradient(
                CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.genericGrayGamma2_2)!,
                           colors: [black(0.42), black(0.12)] as CFArray, locations: [0, 1])!,
                start: CGPoint(x: c.x - r, y: c.y - r), end: CGPoint(x: c.x + r, y: c.y + r), options: []
            )
            let highlight = CGMutablePath()
            highlight.addArc(center: c, radius: r - 62, startAngle: .pi * 1.08, endAngle: .pi * 1.42, clockwise: false)
            ctx.addPath(highlight.copy(strokingWithWidth: 34, lineCap: .round, lineJoin: .round, miterLimit: 10))
            ctx.setFillColor(black(0.85))
            ctx.fillPath()
            ctx.restoreGState()
            // Thin rim, still readable at 18 pt.
            ctx.addPath(circle(c, r).copy(strokingWithWidth: 20, lineCap: .round, lineJoin: .round, miterLimit: 10))
            ctx.setFillColor(black(1))
            ctx.fillPath()
            ctx.addPath(sparklesPath())
            ctx.setFillColor(black(1))
            ctx.fillPath()
            return true
        }
        image.isTemplate = true
        return image
    }
}
