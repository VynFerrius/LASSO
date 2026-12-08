import AppKit
import CoreGraphics

/// Demo-mode stand-in for ScreenCaptureKit: renders a synthetic "dashboard"
/// image of the requested size, so the whole flow can be tried without the
/// Screen Recording permission and without capturing anything real.
public struct DemoCapturer: ScreenCapturer {
    public init() {}

    public func capture(_ request: CaptureRequest) async throws -> CGImage {
        try Self.render(size: request.pixelSize)
    }

    public static func render(size: CGSize) throws -> CGImage {
        let w = max(Int(size.width), 8), h = max(Int(size.height), 8)
        guard let ctx = CGContext(
            data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { throw CaptureError.displayNotFound }

        let W = CGFloat(w), H = CGFloat(h)
        ctx.setFillColor(CGColor(srgbRed: 0.97, green: 0.97, blue: 0.98, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))

        let unit = min(W, H) / 10
        let gc = NSGraphicsContext(cgContext: ctx, flipped: false)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = gc
        let title: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: max(unit * 0.9, 8), weight: .semibold),
            .foregroundColor: NSColor(white: 0.12, alpha: 1),
        ]
        ("Ventas por trimestre (demo)" as NSString).draw(at: CGPoint(x: unit * 0.6, y: H - unit * 1.5), withAttributes: title)

        let values: [CGFloat] = [0.45, 0.62, 0.38, 0.85]
        let labels = ["T1", "T2", "T3", "T4"]
        let chart = CGRect(x: unit * 0.8, y: unit * 1.4, width: W - unit * 1.6, height: H - unit * 3.6)
        let slot = chart.width / CGFloat(values.count)
        let small: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: max(unit * 0.55, 7), weight: .medium),
            .foregroundColor: NSColor(white: 0.35, alpha: 1),
        ]
        for (i, v) in values.enumerated() {
            let bar = CGRect(x: chart.minX + slot * CGFloat(i) + slot * 0.2, y: chart.minY,
                             width: slot * 0.6, height: chart.height * v)
            ctx.setFillColor(i == 3 ? CGColor(srgbRed: 0.16, green: 0.16, blue: 0.18, alpha: 1)
                                    : CGColor(srgbRed: 0.72, green: 0.72, blue: 0.76, alpha: 1))
            ctx.addPath(CGPath(roundedRect: bar, cornerWidth: min(bar.width / 6, 6), cornerHeight: min(bar.width / 6, 6), transform: nil))
            ctx.fillPath()
            (labels[i] as NSString).draw(at: CGPoint(x: bar.midX - unit * 0.3, y: chart.minY - unit * 0.9), withAttributes: small)
        }
        NSGraphicsContext.restoreGraphicsState()
        guard let image = ctx.makeImage() else { throw CaptureError.displayNotFound }
        return image
    }
}
