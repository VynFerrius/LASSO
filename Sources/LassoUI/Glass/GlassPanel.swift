import AppKit
import SwiftUI

/// Borderless floating panel: a light blur under a very transparent black
/// tint (no colour cast from the wallpaper), continuous rounded corners.
@MainActor
public class GlassPanel: NSPanel {
    public static let cornerRadius: CGFloat = 22
    /// Opacity of the blur material (1 = system blur, lower = lighter).
    static let blurStrength: CGFloat = 0.75
    /// Opacity of the black tint drawn over the blur.
    static let tintOpacity: Double = 0.45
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
        // Fading the material lets some of the sharp background through:
        // a softer blur than the system default.
        glass.alphaValue = Self.blurStrength

        let host = NSHostingView(rootView: rootView.environment(\.colorScheme, .dark))
        let container = NSView()
        for view in [glass, host] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            container.addSubview(view)
            NSLayoutConstraint.activate([
                view.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                view.trailingAnchor.constraint(equalTo: container.trailingAnchor),
                view.topAnchor.constraint(equalTo: container.topAnchor),
                view.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            ])
        }
        contentView = container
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
        content
            .background(
                RoundedRectangle(cornerRadius: GlassPanel.cornerRadius, style: .continuous)
                    .fill(Color.black.opacity(GlassPanel.tintOpacity))
            )
            .overlay(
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
