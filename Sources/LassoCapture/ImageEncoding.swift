import AppKit
import CoreGraphics

public enum ImageEncoding {
    /// Longest side sent to the models. Larger captures are downscaled
    /// (both APIs resize anyway; sending less is faster and cheaper).
    public static let maxDimension = 2048

    /// PNG bytes of `image`, downscaled so its longest side is ≤ `maxDimension`.
    public static func png(from image: CGImage, maxDimension: Int = maxDimension) -> Data? {
        let scaled = downscaled(image, maxDimension: maxDimension) ?? image
        return NSBitmapImageRep(cgImage: scaled).representation(using: .png, properties: [:])
    }

    public static func fittedSize(width: Int, height: Int, maxDimension: Int) -> (width: Int, height: Int) {
        let longest = max(width, height)
        guard longest > maxDimension else { return (width, height) }
        let factor = Double(maxDimension) / Double(longest)
        return (max(1, Int((Double(width) * factor).rounded())), max(1, Int((Double(height) * factor).rounded())))
    }

    static func downscaled(_ image: CGImage, maxDimension: Int) -> CGImage? {
        let size = fittedSize(width: image.width, height: image.height, maxDimension: maxDimension)
        guard size.width != image.width || size.height != image.height,
              let ctx = CGContext(data: nil, width: size.width, height: size.height, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.interpolationQuality = .high
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: size.width, height: size.height))
        return ctx.makeImage()
    }
}
