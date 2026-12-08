import UIKit

/// One frame of the screen, composited once, used as the sampling source for the live glass over an open menu (#W1521).
///
/// A `UIVisualEffectView` samples whatever is behind it, and behind it is the game's GL view, which changes every frame:
/// the blur is re-composited every frame even while the menu just sits there, and every switch back to the live blur
/// froze the UI for ~270 ms. An opaque bitmap of the screen placed between the game and the card gives the blur a source
/// that never changes, so the material stays a real blur and still costs nothing after the capture.
///
/// The capture is the render server's own composite (`UIScreen.snapshotView`), the only snapshot that contains the GL
/// layer; it is drawn into an image once, in an opaque context.
enum ZFrozenBackdrop {
    struct Frame {
        let image: UIImage?
        let ms: Double
        let size: CGSize
    }

    /// A capture slower than this is not worth a visible pause on the tap: no frozen layer is installed and the live
    /// blur stays exactly as it was in 0.5.28 (never a black card, never a blocked tap).
    static let maxCaptureMs = 80.0

    /// Captures the screen for `window`.
    static func capture(window: UIWindow?) -> Frame {
        let started = CFAbsoluteTimeGetCurrent()
        guard let window, window.bounds.width > 1, window.bounds.height > 1 else {
            NSLog("[ZControl] frozen backdrop blank reason=no-window")
            return Frame(image: nil, ms: 0, size: .zero)
        }
        // UIScreen.snapshotView returns a non-optional view (the optional one is UIView.snapshotView); it is the
        // render-server composite, which is what contains the game's GL layer.
        let shot = window.screen.snapshotView(afterScreenUpdates: false)
        guard shot.bounds.width > 0, shot.bounds.height > 0 else {
            NSLog("[ZControl] frozen backdrop blank reason=empty-shot")
            return Frame(image: nil, ms: 0, size: .zero)
        }
        let size = shot.bounds.size
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = window.screen.scale
        format.opaque = true
        let image = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            shot.drawHierarchy(in: CGRect(origin: .zero, size: size), afterScreenUpdates: false)
        }
        let ms = (CFAbsoluteTimeGetCurrent() - started) * 1000
        guard !isBlank(image) else {
            NSLog("[ZControl] frozen backdrop blank reason=uniform ms=%.1f size=%.0fx%.0f",
                  ms, size.width, size.height)
            return Frame(image: nil, ms: ms, size: size)
        }
        guard ms <= maxCaptureMs else {
            NSLog("[ZControl] frozen backdrop blank reason=slow ms=%.1f size=%.0fx%.0f",
                  ms, size.width, size.height)
            return Frame(image: nil, ms: ms, size: size)
        }
        NSLog("[ZControl] frozen backdrop ms=%.1f src=snapshot size=%.0fx%.0f", ms, size.width, size.height)
        return Frame(image: image, ms: ms, size: size)
    }

    /// Crops one surface's rectangle out of a captured frame. `rect` is in the captured image's own point space (the
    /// screen), so the caller converts its glass view's frame into window coordinates first. The result is opaque and
    /// only as large as that surface: the game stays live everywhere else (#W1522).
    static func crop(_ image: UIImage, to rect: CGRect) -> UIImage? {
        guard let cg = image.cgImage else { return nil }
        let scale = image.scale
        let pixels = CGRect(x: rect.minX * scale, y: rect.minY * scale,
                            width: rect.width * scale, height: rect.height * scale).integral
        let inside = pixels.intersection(CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
        guard inside.width > 1, inside.height > 1, let cropped = cg.cropping(to: inside) else {
            NSLog("[ZControl] frozen backdrop blank reason=crop-empty rect=%@",
                  NSCoder.string(for: rect))
            return nil
        }
        return UIImage(cgImage: cropped, scale: scale, orientation: .up)
    }

    /// A blank capture (a black or flat frame) means the GL layer was not part of the snapshot; the live blur stays.
    private static func isBlank(_ image: UIImage) -> Bool {
        guard let cg = image.cgImage else { return true }
        let side = 8
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        var blank = true
        pixels.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(data: buffer.baseAddress, width: side, height: side,
                                          bitsPerComponent: 8, bytesPerRow: side * 4,
                                          space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
            context.draw(cg, in: CGRect(x: 0, y: 0, width: side, height: side))
            var low = 255
            var high = 0
            for index in stride(from: 0, to: buffer.count, by: 4) {
                let luminance = (Int(buffer[index]) * 30 + Int(buffer[index + 1]) * 59
                                 + Int(buffer[index + 2]) * 11) / 100
                low = min(low, luminance)
                high = max(high, luminance)
            }
            blank = high - low < 3
        }
        return blank
    }
}
