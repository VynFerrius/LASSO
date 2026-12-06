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
///
/// After a selection is made the overlay *holds*: the selected region stays
/// highlighted (the rest of the screen softly dimmed) while the user asks
/// about it. A click outside the selection asks to dismiss; the owner calls
/// `dismiss()` when the conversation closes.
@MainActor
public final class SelectionOverlay {
    /// Called when, while holding, the user clicks outside the selection.
    public var onDismissRequest: (() -> Void)?

    private var windows: [OverlayWindow] = []
    private var completion: ((Selection?) -> Void)?
    private var previousApp: NSRunningApplication?

    public init() {}

    /// Overlay windows are on screen (selecting or holding).
    public var isActive: Bool { !windows.isEmpty }
    /// A selection was made and is being shown.
    public private(set) var isHolding = false

    public func begin(completion: @escaping (Selection?) -> Void) {
        guard !isActive else { return }
        self.completion = completion
        previousApp = NSWorkspace.shared.frontmostApplication
        for screen in NSScreen.screens {
            let window = OverlayWindow(screen: screen)
            let view = window.selectionView
            view.onFinish = { [weak self] rect in self?.finish(rect, on: screen) }
            view.onCancel = { [weak self] in self?.handleCancel() }
            window.orderFrontRegardless()
            windows.append(window)
        }
        NSApp.activate(ignoringOtherApps: true)
        let mouse = NSEvent.mouseLocation
        let key = windows.first { $0.frame.contains(mouse) } ?? windows.first
        key?.makeKey()
        NSCursor.crosshair.push()
    }

    /// Removes the overlay (selecting or holding).
    public func dismiss() {
        guard isActive else { return }
        if !isHolding { NSCursor.pop() }
        let wasHolding = isHolding
        isHolding = false
        windows.forEach { $0.orderOut(nil) }
        windows.removeAll()
        let done = completion
        completion = nil
        if !wasHolding { done?(nil) }
        previousApp?.activate()
    }

    private func handleCancel() {
        if isHolding { onDismissRequest?() } else { dismiss() }
    }

    private func finish(_ rect: CGRect, on screen: NSScreen) {
        guard isActive, !isHolding,
              let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else { return }
        NSCursor.pop()
        isHolding = true
        for window in windows {
            let local = window.screenFrame == screen.frame
                ? rect.offsetBy(dx: -screen.frame.minX, dy: -screen.frame.minY)
                : nil
            window.selectionView.hold(local)
        }
        let done = completion
        completion = nil
        done?(Selection(rect: rect, displayID: number.uint32Value, screenFrame: screen.frame, backingScale: screen.backingScaleFactor))
    }
}

final class OverlayWindow: NSPanel {
    let selectionView: SelectionView
    let screenFrame: CGRect

    init(screen: NSScreen) {
        screenFrame = screen.frame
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
    }

    override var canBecomeKey: Bool { true }
}

final class SelectionView: NSView {
    var onFinish: ((CGRect) -> Void)?
    var onCancel: (() -> Void)?

    private var start: CGPoint?
    private var current: CGRect = .zero
    private var holding = false

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: holding ? .arrow : .crosshair)
    }

    /// Switch to the "holding" look; `rect` is the selection in this view's
    /// coordinates, or nil on other screens.
    func hold(_ rect: CGRect?) {
        holding = true
        current = rect ?? .zero
        start = nil
        window?.invalidateCursorRects(for: self)
        needsDisplay = true
    }

    override func mouseDown(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        if holding {
            if !current.contains(p) { onCancel?() }
            return
        }
        window?.makeKey()
        start = p
        current = .zero
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        guard !holding, let start else { return }
        let p = convert(event.locationInWindow, from: nil)
        current = SelectionGeometry.clamp(SelectionGeometry.rect(from: start, to: p), to: bounds)
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        guard !holding else { return }
        defer { start = nil }
        guard SelectionGeometry.isLargeEnough(current) else {
            current = .zero
            needsDisplay = true
            return
        }
        // View coordinates → global screen coordinates.
        let origin = window?.frame.origin ?? .zero
        onFinish?(current.offsetBy(dx: origin.x, dy: origin.y))
    }

    override func rightMouseDown(with event: NSEvent) { onCancel?() }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { onCancel?() } else { super.keyDown(with: event) }
    }

    override func cancelOperation(_ sender: Any?) { onCancel?() }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.withAlphaComponent(holding ? 0.32 : 0.42).setFill()
        bounds.fill()
        guard current.width > 0, current.height > 0 else { return }

        // Punch a clear hole for the selection.
        NSColor.clear.setFill()
        current.fill(using: .copy)

        if holding {
            // Soft glow + crisp hairline: the region being asked about.
            NSGraphicsContext.saveGraphicsState()
            let glow = NSShadow()
            glow.shadowColor = NSColor.white.withAlphaComponent(0.55)
            glow.shadowBlurRadius = 10
            glow.set()
            let border = NSBezierPath(rect: current.insetBy(dx: -1, dy: -1))
            border.lineWidth = 2
            NSColor.white.withAlphaComponent(0.9).setStroke()
            border.stroke()
            NSGraphicsContext.restoreGraphicsState()
        } else {
            let border = NSBezierPath(rect: current.insetBy(dx: 0.5, dy: 0.5))
            border.lineWidth = 1
            NSColor.white.withAlphaComponent(0.95).setStroke()
            border.stroke()
            drawSizeLabel()
        }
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
