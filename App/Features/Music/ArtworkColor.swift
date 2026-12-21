import AppKit
import SwiftUI

enum ArtworkColor {
    /// A lively dominant color: the average of the image weighted by
    /// saturation, so grey borders do not wash it out.
    static func dominant(of image: NSImage) -> Color {
        guard let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return Tokens.orange }
        let side = 16
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        guard let context = CGContext(
            data: &pixels, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return Tokens.orange }
        context.interpolationQuality = .medium
        context.draw(cg, in: CGRect(x: 0, y: 0, width: side, height: side))

        var r = 0.0, g = 0.0, b = 0.0, total = 0.0
        for i in stride(from: 0, to: pixels.count, by: 4) {
            let pr = Double(pixels[i]) / 255, pg = Double(pixels[i + 1]) / 255, pb = Double(pixels[i + 2]) / 255
            let high = max(pr, pg, pb), low = min(pr, pg, pb)
            let weight = 0.05 + (high - low) * high
            r += pr * weight; g += pg * weight; b += pb * weight; total += weight
        }
        guard total > 0 else { return Tokens.orange }
        let color = NSColor(srgbRed: r / total, green: g / total, blue: b / total, alpha: 1)
        var hue: CGFloat = 0, sat: CGFloat = 0, bri: CGFloat = 0
        color.getHue(&hue, saturation: &sat, brightness: &bri, alpha: nil)
        // Bright enough to read on black.
        return Color(nsColor: NSColor(hue: hue, saturation: min(max(sat, 0.35), 1), brightness: max(bri, 0.75), alpha: 1))
    }
}
