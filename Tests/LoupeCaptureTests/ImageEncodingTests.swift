import Testing
import AppKit
@testable import LoupeCapture

@Suite struct ImageEncodingTests {
    @Test func keepsSmallImages() {
        #expect(ImageEncoding.fittedSize(width: 800, height: 600, maxDimension: 2048) == (800, 600))
    }

    @Test func downscalesLongestSide() {
        let s = ImageEncoding.fittedSize(width: 4096, height: 1024, maxDimension: 2048)
        #expect(s.width == 2048 && s.height == 512)
    }

    @Test func producesDecodablePNG() throws {
        let image = try DemoCapturer.render(size: CGSize(width: 3000, height: 1000))
        let data = try #require(ImageEncoding.png(from: image))
        let rep = try #require(NSBitmapImageRep(data: data))
        #expect(rep.pixelsWide == 2048)
        #expect(Array(data.prefix(4)) == [0x89, 0x50, 0x4E, 0x47])
    }
}
