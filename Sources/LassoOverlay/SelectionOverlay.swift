import AppKit

/// The region the user selected.
public struct Selection: Equatable, Sendable {
    /// In AppKit global coordinates.
    public let rect: CGRect
    public let displayID: CGDirectDisplayID
    /// Frame of the display the selection is on (global coordinates).
    public let screenFrame: CGRect
    public let backingScale: CGFloat
}

/// Dims every screen and lets the user drag out a rectangle, like ⌘⇧4.
/// Esc or a right click cancels.
@MainActor
public final class SelectionOverlay {
    private var windows: [OverlayWindow] = []
    private var completion: ((Selection?) -> Void)?
    private var previousApp: NSRunningApplication?

    public init() {}

    public var isActive: Bool { !windows.isEmpty }

    public func begin(completion: @escaping (Selection?) -> Void) {
        guard !isActive else { return }
        self.completion = completion
        previousApp = NSWorkspace.shared.frontmostApplication
        for screen in NSScreen.screens {
            let window = OverlayWindow(screen: screen)
            window.selectionView.onFinish = { [weak self] rect in self?.finish(rect, on: screen) }
            window.selectionView.onCancel = { [weak self] in self?.finish(nil, on: screen) }
            window.orderFrontRegardless()
            windows.append(window)
        }
        NSApp.activate(ignoringOtherApps: true)
        let mouse = NSEvent.mouseLocation
        let key = windows.first { $0.frame.contains(mouse) } ?? windows.first
        key?.makeKey()
        NSCursor.crosshair.push()
    }

    public func cancel() {
        finish(nil, on: nil)
    }

    private func finish(_ rect: CGRect?, on screen: NSScreen?) {
        guard isActive else { return }
        NSCursor.pop()
        windows.forEach { $0.orderOut(nil) }
        windows.removeAll()
        let done = completion
        completion = nil
        guard let rect, let screen,
              let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else {
            previousApp?.activate()
            done?(nil)
            return
        }
        done?(Selection(rect: rect, displayID: number.uint32Value, screenFrame: screen.frame, backingScale: screen.backingScaleFactor))
    }
}

final class OverlayWindow: NSPanel {
    let selectionView: SelectionView

    init(screen: NSScreen) {
        selectionView = SelectionView(frame: CGRect(origin: .zero, size: screen.frame.size))
        super.init(contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        setFrame(screen.frame, display: false)
        level = .screenSaver
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        ignoresMouseEvents = false
        acceptsMouseMovedEvents = true
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        contentView = selectionView
        selectionView.screenFrame = screen.frame
    }

    override var canBecomeKey: Bool { true }
}

final class SelectionView: NSView {
    var onFinish: ((CGRect) -> Void)?
    var onCancel: (() -> Void)?
    var screenFrame: CGRect = .zero

    private var start: CGPoint?
    private var current: CGRect = .zero

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .crosshair)
    }

    override func mouseDown(with event: NSEvent) {
        window?.makeKey()
        start = convert(event.locationInWindow, from: nil)
        current = .zero
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        guard let start else { return }
        let p = convert(event.locationInWindow, from: nil)
        current = SelectionGeometry.clamp(SelectionGeometry.rect(from: start, to: p), to: bounds)
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        defer { start = nil }
        guard SelectionGeometry.isLargeEnough(current) else {
            current = .zero
            needsDisplay = true
            return
        }
        // View coordinates → global screen coordinates.
        let global = current.offsetBy(dx: screenFrame.minX, dy: screenFrame.minY)
        onFinish?(global)
    }

    override func rightMouseDown(with event: NSEvent) { onCancel?() }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { onCancel?() } else { super.keyDown(with: event) }
    }

    override func cancelOperation(_ sender: Any?) { onCancel?() }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.withAlphaComponent(0.42).setFill()
        bounds.fill()
        guard current.width > 0, current.height > 0 else { return }

        // Punch a clear hole for the selection.
        NSColor.clear.setFill()
        current.fill(using: .copy)

        let border = NSBezierPath(rect: current.insetBy(dx: 0.5, dy: 0.5))
        border.lineWidth = 1
        NSColor.white.withAlphaComponent(0.95).setStroke()
        border.stroke()

        drawSizeLabel()
    }

    private func drawSizeLabel() {
        let scale = window?.backingScaleFactor ?? 2
        let text = "\(Int(current.width * scale)) × \(Int(current.height * scale))"
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .medium),
            .foregroundColor: NSColor.white,
        ]
        let size = (text as NSString).size(withAttributes: attrs)
        let pad = CGSize(width: 7, height: 3)
        var origin = CGPoint(x: current.maxX - size.width - pad.width * 2, y: current.minY - size.height - pad.height * 2 - 6)
        if origin.y < bounds.minY + 4 { origin.y = current.minY + 6 }
        origin.x = max(origin.x, bounds.minX + 4)
        let pill = CGRect(origin: origin, size: CGSize(width: size.width + pad.width * 2, height: size.height + pad.height * 2))
        NSColor.black.withAlphaComponent(0.75).setFill()
        NSBezierPath(roundedRect: pill, xRadius: pill.height / 2, yRadius: pill.height / 2).fill()
        (text as NSString).draw(at: CGPoint(x: pill.minX + pad.width, y: pill.minY + pad.height), withAttributes: attrs)
    }
}
