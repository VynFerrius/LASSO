import AppKit
import CoreGraphics
import ScreenCaptureKit

/// What to capture: a rectangle on one display.
public struct CaptureRequest: Equatable, Sendable {
    /// Display-local rect in points, origin top-left.
    public let localRect: CGRect
    public let displayID: CGDirectDisplayID
    public let scale: CGFloat

    public init(localRect: CGRect, displayID: CGDirectDisplayID, scale: CGFloat) {
        self.localRect = localRect
        self.displayID = displayID
        self.scale = scale
    }

    public var pixelSize: CGSize {
        CGSize(width: (localRect.width * scale).rounded(), height: (localRect.height * scale).rounded())
    }
}

public protocol ScreenCapturer: Sendable {
    func capture(_ request: CaptureRequest) async throws -> CGImage
}

public enum CaptureError: LocalizedError {
    case permissionDenied
    case displayNotFound

    public var errorDescription: String? {
        switch self {
        case .permissionDenied: "LASSO no tiene permiso de Grabación de pantalla."
        case .displayNotFound: "No se encontró la pantalla de la selección."
        }
    }
}

/// Captures only the requested region with ScreenCaptureKit. LASSO's own
/// windows (overlay, chat) are excluded from the image.
public struct SCKCapturer: ScreenCapturer {
    public init() {}

    public func capture(_ request: CaptureRequest) async throws -> CGImage {
        guard ScreenPermission.isGranted else { throw CaptureError.permissionDenied }
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        guard let display = content.displays.first(where: { $0.displayID == request.displayID }) else {
            throw CaptureError.displayNotFound
        }
        let ownPID = ProcessInfo.processInfo.processIdentifier
        let ownApps = content.applications.filter { $0.processID == ownPID }
        let filter = SCContentFilter(display: display, excludingApplications: ownApps, exceptingWindows: [])

        let config = SCStreamConfiguration()
        config.sourceRect = request.localRect
        config.width = Int(request.pixelSize.width)
        config.height = Int(request.pixelSize.height)
        config.showsCursor = false
        config.captureResolution = .best
        config.colorSpaceName = CGColorSpace.sRGB
        return try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
    }
}

/// Screen Recording (TCC) permission helpers.
public enum ScreenPermission {
    public static var isGranted: Bool { CGPreflightScreenCaptureAccess() }

    /// Shows the system prompt the first time; afterwards macOS only lets the
    /// user enable it in System Settings. Returns the current state.
    @discardableResult
    public static func request() -> Bool { CGRequestScreenCaptureAccess() }

    public static let settingsURL = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!

    @MainActor
    public static func openSystemSettings() {
        NSWorkspace.shared.open(settingsURL)
    }
}
