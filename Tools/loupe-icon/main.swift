import AppKit
import LoupeUI

// Usage: swift run loupe-icon <output-dir>
// Writes AppIcon.iconset/ (all macOS sizes) and logo.png (1024 px).

let outDir = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "Resources", isDirectory: true)
let iconset = outDir.appendingPathComponent("AppIcon.iconset", isDirectory: true)
try? FileManager.default.removeItem(at: iconset)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

func write(_ pixels: Int, to url: URL) throws {
    guard let data = LogoArtwork.appIconPNG(pixels: pixels) else {
        throw NSError(domain: "loupe-icon", code: 1, userInfo: [NSLocalizedDescriptionKey: "render failed"])
    }
    try data.write(to: url)
}

for base in [16, 32, 128, 256, 512] {
    try write(base, to: iconset.appendingPathComponent("icon_\(base)x\(base).png"))
    try write(base * 2, to: iconset.appendingPathComponent("icon_\(base)x\(base)@2x.png"))
}
try write(1024, to: outDir.appendingPathComponent("logo.png"))
for (layout, base) in [(LogoArtwork.WordmarkLayout.lensBeside, "logo-wordmark"), (.lensAsO, "logo-wordmark-o")] {
    for (style, suffix) in [(LogoArtwork.LockupStyle.onDark, "dark"), (.onLight, "light")] {
        guard let data = LogoArtwork.wordmarkPNG(fontSize: 300, style: style, layout: layout) else { fatalError("wordmark render failed") }
        try data.write(to: outDir.appendingPathComponent("\(base)-\(suffix).png"))
    }
}
print("Wrote \(iconset.path), logo.png and the wordmarks")

// Menu bar glyph preview (template image drawn black on transparent), 4× for inspection.
let glyph = LogoArtwork.menuBarImage(pointSize: 72)
if let tiff = glyph.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
   let png = rep.representation(using: .png, properties: [:]) {
    try png.write(to: outDir.appendingPathComponent("menubar-preview.png"))
}
