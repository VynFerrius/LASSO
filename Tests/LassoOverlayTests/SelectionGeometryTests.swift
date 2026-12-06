import Testing
import CoreGraphics
@testable import LassoOverlay

@Suite struct SelectionGeometryTests {
    @Test func normalisesDragInAnyDirection() {
        let r = SelectionGeometry.rect(from: CGPoint(x: 100, y: 50), to: CGPoint(x: 20, y: 80))
        #expect(r == CGRect(x: 20, y: 50, width: 80, height: 30))
    }

    @Test func clampsToScreen() {
        let r = SelectionGeometry.clamp(CGRect(x: -10, y: -10, width: 50, height: 50), to: CGRect(x: 0, y: 0, width: 100, height: 100))
        #expect(r == CGRect(x: 0, y: 0, width: 40, height: 40))
        #expect(SelectionGeometry.clamp(CGRect(x: 200, y: 200, width: 5, height: 5), to: CGRect(x: 0, y: 0, width: 100, height: 100)) == .zero)
    }

    @Test func ignoresTinySelections() {
        #expect(!SelectionGeometry.isLargeEnough(CGRect(x: 0, y: 0, width: 3, height: 100)))
        #expect(SelectionGeometry.isLargeEnough(CGRect(x: 0, y: 0, width: 6, height: 6)))
    }

    @Test func convertsToDisplayLocalTopLeft() {
        // Primary screen 1440×900 at origin.
        let primary = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let sel = CGRect(x: 100, y: 700, width: 200, height: 100) // near the top
        #expect(SelectionGeometry.displayLocalRect(sel, screenFrame: primary) == CGRect(x: 100, y: 100, width: 200, height: 100))
    }

    @Test func convertsOnSecondaryDisplayLeftAndAbove() {
        let secondary = CGRect(x: -1920, y: 900, width: 1920, height: 1080)
        let sel = CGRect(x: -1900, y: 1880, width: 300, height: 50)
        #expect(SelectionGeometry.displayLocalRect(sel, screenFrame: secondary) == CGRect(x: 20, y: 50, width: 300, height: 50))
    }

    @Test func panelGoesRightWhenItFits() {
        let visible = CGRect(x: 0, y: 0, width: 1440, height: 875)
        let o = SelectionGeometry.panelOrigin(for: CGSize(width: 400, height: 500), beside: CGRect(x: 100, y: 300, width: 300, height: 200), in: visible)
        #expect(o == CGPoint(x: 412, y: 0))
    }

    @Test func panelFlipsLeftNearRightEdge() {
        let visible = CGRect(x: 0, y: 0, width: 1440, height: 875)
        let o = SelectionGeometry.panelOrigin(for: CGSize(width: 400, height: 300), beside: CGRect(x: 1100, y: 400, width: 300, height: 200), in: visible)
        #expect(o == CGPoint(x: 688, y: 300))
    }

    @Test func panelStaysOnScreenForFullScreenSelection() {
        let visible = CGRect(x: 0, y: 0, width: 1440, height: 875)
        let o = SelectionGeometry.panelOrigin(for: CGSize(width: 400, height: 300), beside: visible, in: visible)
        #expect(visible.contains(CGRect(origin: o, size: CGSize(width: 400, height: 300))))
    }

    @Test func bottomAnchoredPanelAlignsWithSelectionBottomAndStaysVisible() {
        let visible = CGRect(x: 0, y: 0, width: 1440, height: 875)
        let size = CGSize(width: 480, height: 600)
        let sel = CGRect(x: 100, y: 200, width: 300, height: 200)
        let o = SelectionGeometry.bottomAnchoredOrigin(maxSize: size, beside: sel, in: visible)
        #expect(o.x == sel.maxX + 12)
        #expect(o.y == sel.minY)
        // Near the top: pushed down so the fully grown panel still fits.
        let high = CGRect(x: 100, y: 700, width: 300, height: 150)
        let h = SelectionGeometry.bottomAnchoredOrigin(maxSize: size, beside: high, in: visible)
        #expect(visible.contains(CGRect(origin: h, size: size)))
    }

    @Test func bottomAnchoredPanelIsAlwaysOnTheRight() {
        let visible = CGRect(x: 0, y: 0, width: 1440, height: 875)
        let size = CGSize(width: 480, height: 600)
        // Room on the left only: still goes right, pushed back inside the screen.
        let sel = CGRect(x: 900, y: 100, width: 400, height: 200)
        let o = SelectionGeometry.bottomAnchoredOrigin(maxSize: size, beside: sel, in: visible)
        #expect(o.x == visible.maxX - size.width)
        #expect(visible.contains(CGRect(origin: o, size: size)))
        let small = CGRect(x: 200, y: 100, width: 100, height: 100)
        #expect(SelectionGeometry.bottomAnchoredOrigin(maxSize: size, beside: small, in: visible).x == small.maxX + 12)
    }
}
