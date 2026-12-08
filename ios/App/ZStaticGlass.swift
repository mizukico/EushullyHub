import UIKit
import CoreImage

/// The static-material experiment's primary source (W1467): the popup captures the screen once, blurs that bitmap once
/// and keeps it as the material. A live blur samples the game behind it on every frame, and the game never stops drawing,
/// so the cost is paid even while the card just sits there; a captured bitmap costs nothing after the capture.
///
/// The fallback is the pre-rendered card from `ZGlassAssets` (a stretched nine-part PNG): if the capture plus the blur
/// takes longer than 50 ms, or the screen comes back blank (a GL layer is not part of the client-side render tree), the
/// popup uses that asset instead, so a slow or unreadable capture never shows a black card. Every build logs which path
/// it took: `[ZControl] static glass build ms=… src=snapshot|png cache=hit|miss`.
enum ZStaticGlass {
    struct Result {
        let image: UIImage?
        let ms: Double
        let src: String
        let cache: String
    }

    /// The ZS material's blur radius in points; CoreImage works in pixels, so it is scaled by the screen.
    private static let blurRadius: CGFloat = 14
    /// Above this the capture path is too slow for a tap and the pre-rendered asset takes over (W1467 B3).
    private static let maxBuildMs = 50.0
    /// How long a captured material may be reused: the game behind it is moving, so this only covers a close/reopen
    /// inside the same gesture, never a minutes-later open.
    private static let cacheLifetime: CFAbsoluteTime = 2.0

    private static let context = CIContext(options: [.useSoftwareRenderer: false])
    private static var cache: [String: (image: UIImage, at: CFAbsoluteTime)] = [:]

    /// One material for `rect` (in `host`'s coordinates). `light` picks the fallback asset's light or dark composite.
    static func material(for rect: CGRect, host: UIView, tint: UIColor, light: Bool, seed: String,
                         radius: CGFloat) -> Result {
        let started = CFAbsoluteTimeGetCurrent()
        let key = cacheKey(rect: rect, host: host, seed: seed, light: light)
        if let hit = cache[key], CFAbsoluteTimeGetCurrent() - hit.at < cacheLifetime {
            return Result(image: hit.image, ms: 0, src: "snapshot", cache: "hit")
        }

        var source = "snapshot"
        var image = capture(rect: rect, host: host, tint: tint)
        let spent = (CFAbsoluteTimeGetCurrent() - started) * 1000
        if image == nil || spent > maxBuildMs {
            // Too slow or unreadable: the asset is instant and its material was measured against the live look.
            image = ZGlassAssets.card(tint: tint, radius: radius, light: light)
            source = "png"
            NSLog("[ZControl] static glass slow ms=%.1f>%.0f -> asset", spent, maxBuildMs)
        }
        let ms = (CFAbsoluteTimeGetCurrent() - started) * 1000
        if let image {
            cache[key] = (image, CFAbsoluteTimeGetCurrent())
        }
        NSLog("[ZControl] static glass build ms=%.1f src=%@ cache=miss seed=%@", ms, source, seed)
        return Result(image: image, ms: ms, src: source, cache: "miss")
    }

    private static func cacheKey(rect: CGRect, host: UIView, seed: String, light: Bool) -> String {
        let scale = UIScreen.main.scale
        return "\(seed)|\(light ? "l" : "d")|\(Int((rect.width * scale).rounded()))x\(Int((rect.height * scale).rounded()))"
    }

    /// Captures the screen as the render server has it (the only way to see the game's GL layer), crops to `rect`,
    /// blurs it once and paints the tint on top.
    private static func capture(rect: CGRect, host: UIView, tint: UIColor) -> UIImage? {
        guard let window = host.window else {
            NSLog("[ZControl] static glass no window")
            return nil
        }
        let inWindow = window.convert(rect, to: nil)
        guard inWindow.width >= 2, inWindow.height >= 2 else {
            NSLog("[ZControl] static glass rect too small %.1fx%.1f", inWindow.width, inWindow.height)
            return nil
        }
        // `UIScreen.snapshotView` returns a non-optional view (the optional one is `UIView.snapshotView`). The screen
        // snapshot is the render server's composite, which is the only one that shows the game's GL layer; a window
        // snapshot would capture our own overlay instead and lose the whole point of the experiment (W1515).
        let shot = window.screen.snapshotView(afterScreenUpdates: false)
        guard shot.bounds.width > 0, shot.bounds.height > 0 else {
            NSLog("[ZControl] static glass capture blank reason=empty-shot")
            return nil
        }
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = window.screen.scale
        format.opaque = false
        let size = inWindow.size
        let raw = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            shot.drawHierarchy(in: CGRect(x: -inWindow.minX, y: -inWindow.minY,
                                          width: shot.bounds.width, height: shot.bounds.height),
                               afterScreenUpdates: false)
        }
        guard !isBlank(raw) else {
            NSLog("[ZControl] static glass capture blank size=%.0fx%.0f", size.width, size.height)
            return nil
        }
        guard let blurred = blur(raw) else {
            NSLog("[ZControl] static glass blur failed size=%.0fx%.0f", size.width, size.height)
            return nil
        }
        // The tint goes on top of the blur, exactly like the live material's fill view.
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            blurred.draw(in: CGRect(origin: .zero, size: size))
            tint.setFill()
            context.fill(CGRect(origin: .zero, size: size))
        }
    }

    private static func blur(_ image: UIImage) -> UIImage? {
        guard let cg = image.cgImage else {
            NSLog("[ZControl] static glass blur failed reason=no-cgimage")
            return nil
        }
        let input = CIImage(cgImage: cg)
        guard let filter = CIFilter(name: "CIGaussianBlur") else {
            NSLog("[ZControl] static glass blur failed reason=no-filter")
            return nil
        }
        filter.setValue(input, forKey: kCIInputImageKey)
        filter.setValue(blurRadius * image.scale, forKey: kCIInputRadiusKey)
        guard let output = filter.outputImage?.cropped(to: input.extent),
              let out = context.createCGImage(output, from: input.extent) else {
            NSLog("[ZControl] static glass blur failed reason=no-output")
            return nil
        }
        return UIImage(cgImage: out, scale: image.scale, orientation: .up)
    }

    /// A blank capture (a black or flat frame) means the GL layer was not part of the snapshot: the asset takes over.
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
