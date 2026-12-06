import Testing
import CoreGraphics
@testable import LassoCapture

/// Only the demo capturer is exercised here: the real one would trigger the
/// Screen Recording permission prompt.
@Suite struct DemoCapturerTests {
    @Test func rendersAtRequestedPixelSize() async throws {
        let request = CaptureRequest(localRect: CGRect(x: 10, y: 10, width: 320, height: 180), displayID: 1, scale: 2)
        #expect(request.pixelSize == CGSize(width: 640, height: 360))
        let image = try await DemoCapturer().capture(request)
        #expect(image.width == 640)
        #expect(image.height == 360)
    }

    @Test func handlesTinySizes() throws {
        let image = try DemoCapturer.render(size: CGSize(width: 1, height: 1))
        #expect(image.width >= 8)
    }
}
