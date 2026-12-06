import AppKit
import SwiftUI

/// Borderless floating panel with a neutral, highly translucent blur
/// (graphite, no colour cast) and continuous rounded corners.
@MainActor
public class GlassPanel: NSPanel {
    public static let cornerRadius: CGFloat = 22
    /// Above the selection overlay, which sits at `.screenSaver`.
    public static let aboveOverlay = NSWindow.Level(rawValue: NSWindow.Level.screenSaver.rawValue + 1)

    public init<Content: View>(contentRect: CGRect, rootView: Content) {
        super.init(contentRect: contentRect, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        level = Self.aboveOverlay
        isMovableByWindowBackground = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        appearance = NSAppearance(named: .darkAqua)

        let glass = NSVisualEffectView()
        // .hudWindow is the most transparent, colour-neutral material.
        glass.material = .hudWindow
        glass.blendingMode = .behindWindow
        glass.state = .active
        glass.appearance = NSAppearance(named: .vibrantDark)
        glass.maskImage = Self.roundedMask(radius: Self.cornerRadius)

        let host = NSHostingView(rootView: rootView.environment(\.colorScheme, .dark))
        host.translatesAutoresizingMaskIntoConstraints = false
        glass.addSubview(host)
        NSLayoutConstraint.activate([
            host.leadingAnchor.constraint(equalTo: glass.leadingAnchor),
            host.trailingAnchor.constraint(equalTo: glass.trailingAnchor),
            host.topAnchor.constraint(equalTo: glass.topAnchor),
            host.bottomAnchor.constraint(equalTo: glass.bottomAnchor),
        ])
        contentView = glass
    }

    override public var canBecomeKey: Bool { true }

    override public func cancelOperation(_ sender: Any?) {
        close()
    }

    /// Shows the panel with a quick fade.
    public func present() {
        alphaValue = 0
        NSApp.activate(ignoringOtherApps: true)
        makeKeyAndOrderFront(nil)
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.16
            animator().alphaValue = 1
        }
    }

    /// Stretchable rounded-rect mask so the blur gets rounded corners.
    static func roundedMask(radius: CGFloat) -> NSImage {
        let edge = radius * 2 + 1
        let image = NSImage(size: NSSize(width: edge, height: edge), flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        image.resizingMode = .stretch
        return image
    }
}

/// Hairline edge + faint top sheen that makes the blur read as glass.
struct GlassEdge: ViewModifier {
    func body(content: Content) -> some View {
        content.overlay(
            RoundedRectangle(cornerRadius: GlassPanel.cornerRadius, style: .continuous)
                .strokeBorder(
                    LinearGradient(colors: [.white.opacity(0.28), .white.opacity(0.08)], startPoint: .top, endPoint: .bottom),
                    lineWidth: 1
                )
        )
    }
}

extension View {
    func glassEdge() -> some View { modifier(GlassEdge()) }
}
