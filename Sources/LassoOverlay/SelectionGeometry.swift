import CoreGraphics

/// Pure geometry helpers for the selection overlay (unit-tested).
public enum SelectionGeometry {
    /// Smallest selection accepted, in points; anything smaller is a click.
    public static let minimumSide: CGFloat = 6

    /// Normalised rectangle between two drag points.
    public static func rect(from a: CGPoint, to b: CGPoint) -> CGRect {
        CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(a.x - b.x), height: abs(a.y - b.y))
    }

    public static func clamp(_ rect: CGRect, to bounds: CGRect) -> CGRect {
        let r = rect.intersection(bounds)
        return r.isNull ? .zero : r
    }

    public static func isLargeEnough(_ rect: CGRect) -> Bool {
        rect.width >= minimumSide && rect.height >= minimumSide
    }

    /// Converts a rect in AppKit global coordinates (origin at the bottom-left
    /// of the primary screen, y up) to display-local coordinates with the
    /// origin at the display's top-left (what ScreenCaptureKit expects).
    public static func displayLocalRect(_ global: CGRect, screenFrame: CGRect) -> CGRect {
        CGRect(
            x: global.minX - screenFrame.minX,
            y: screenFrame.maxY - global.maxY,
            width: global.width,
            height: global.height
        )
    }

    /// Bottom-left corner for a panel that keeps its bottom edge fixed and
    /// grows upwards to at most `maxSize`: beside the selection, bottom
    /// aligned with it, never leaving `visible` even when fully grown.
    public static func bottomAnchoredOrigin(maxSize: CGSize, beside selection: CGRect, in visible: CGRect, gap: CGFloat = 12) -> CGPoint {
        let origin = panelOrigin(for: maxSize, beside: selection, in: visible, gap: gap)
        let isBeside = origin.x >= selection.maxX || origin.x + maxSize.width <= selection.minX
        let bottom = isBeside ? selection.minY : origin.y
        return CGPoint(x: origin.x, y: min(max(bottom, visible.minY), visible.maxY - maxSize.height))
    }

    /// Where to put a panel of `size` next to the selection: to the right if
    /// it fits, else to the left, else below/above, always inside `visible`.
    public static func panelOrigin(for size: CGSize, beside selection: CGRect, in visible: CGRect, gap: CGFloat = 12) -> CGPoint {
        var origin: CGPoint
        if selection.maxX + gap + size.width <= visible.maxX {
            origin = CGPoint(x: selection.maxX + gap, y: selection.maxY - size.height)
        } else if selection.minX - gap - size.width >= visible.minX {
            origin = CGPoint(x: selection.minX - gap - size.width, y: selection.maxY - size.height)
        } else if selection.minY - gap - size.height >= visible.minY {
            origin = CGPoint(x: selection.minX, y: selection.minY - gap - size.height)
        } else {
            origin = CGPoint(x: selection.minX, y: selection.maxY + gap)
        }
        origin.x = min(max(origin.x, visible.minX), visible.maxX - size.width)
        origin.y = min(max(origin.y, visible.minY), visible.maxY - size.height)
        return origin
    }
}
