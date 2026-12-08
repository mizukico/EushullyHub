import UIKit
import CoreImage

/// Static frosted material (#W1539/#W1542): every glass surface is a plain `UIView` with an image, never an effect view.
///
/// The material is captured once when the surface opens: the window is drawn with `afterScreenUpdates: true`, which forces
/// a render pass and is the client-side path that actually returns the game's GL content. 0.5.32 used a detached
/// `snapshotView` plus `drawHierarchy(afterScreenUpdates: false)`, which came back blank and was blurred into a solid
/// colour — the user saw a block, not frosted glass. A near-flat frame is now detected by counting distinct colours and
/// rejected, and the surface falls back to a granular texture instead.
enum ZStaticGlass {
    private static let context = CIContext(options: [.useSoftwareRenderer: false])
    private static let textureCache = NSCache<NSString, UIImage>()
    /// The ZS material's blur radius in points; CoreImage works in pixels, so it is scaled by the screen.
    private static let blurRadius: CGFloat = 14
    /// A frame with fewer distinct colours than this is flat (a solid colour gives 1–2): treat it as a blank capture.
    private static let minimumColors = 8

    /// A granular fallback material: tint over fine noise, tiled, so a failed capture still reads as frosted glass instead
    /// of a solid block. It is also the default material of the small chrome (bar, menu, buttons).
    static func texture(tint: UIColor, light: Bool) -> UIImage {
        let key = "tex-\(light ? "l" : "d")-\(tint.description)" as NSString
        if let hit = textureCache.object(forKey: key) { return hit }
        let side: CGFloat = 96
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true
        let image = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { ctx in
            (light ? UIColor(white: 0.80, alpha: 1) : UIColor(white: 0.26, alpha: 1)).setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: side, height: side))
            var generator = SystemRandomNumberGenerator()
            for _ in 0..<3200 {
                let x = CGFloat.random(in: 0..<side, using: &generator)
                let y = CGFloat.random(in: 0..<side, using: &generator)
                let bright = Bool.random(using: &generator)
                (bright ? UIColor(white: 1, alpha: 0.07) : UIColor(white: 0, alpha: 0.07)).setFill()
                ctx.fill(CGRect(x: x, y: y, width: 1, height: 1))
            }
            tint.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: side, height: side))
        }
        let tiled = image.resizableImage(withCapInsets: .zero, resizingMode: .tile)
        textureCache.setObject(tiled, forKey: key)
        return tiled
    }

    /// Distinct colour count of a 32×32 downsample: 1–2 for a solid colour, dozens for a real scene.
    static func distinctColors(_ image: UIImage) -> Int {
        guard let cg = image.cgImage else { return 0 }
        let side = 32
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        var count = 0
        pixels.withUnsafeMutableBytes { buffer in
            guard let ctx = CGContext(data: buffer.baseAddress, width: side, height: side,
                                      bitsPerComponent: 8, bytesPerRow: side * 4,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: side, height: side))
            var seen = Set<Int>()
            for index in stride(from: 0, to: buffer.count, by: 4) {
                let r = Int(buffer[index]) / 8
                let g = Int(buffer[index + 1]) / 8
                let b = Int(buffer[index + 2]) / 8
                seen.insert((r << 10) | (g << 5) | b)
            }
            count = seen.count
        }
        return count
    }

    /// One capture of `rect` (in `host`'s coordinate space), blurred once and tinted. Returns nil when the frame is not
    /// trustworthy (no window, empty, or flat), so the caller can use the texture instead of pasting a solid colour.
    static func captureMaterial(rect: CGRect, host: UIView, tint: UIColor, light: Bool, seed: String) -> UIImage? {
        let started = CFAbsoluteTimeGetCurrent()
        guard let window = host.window else {
            NSLog("[ZControl] static material failed reason=no-window seed=%@", seed)
            return nil
        }
        let inWindow = window.convert(rect, to: nil)
        guard inWindow.width >= 2, inWindow.height >= 2 else {
            NSLog("[ZControl] static material failed reason=rect seed=%@", seed)
            return nil
        }
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = window.screen.scale
        format.opaque = true
        // Draw the window itself with afterScreenUpdates: true. A detached snapshotView drawn with
        // afterScreenUpdates: false is blank, which is exactly the solid block 0.5.32 showed (#W1542).
        let full = UIGraphicsImageRenderer(size: window.bounds.size, format: format).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        guard let cg = full.cgImage else {
            NSLog("[ZControl] static material failed reason=no-cgimage seed=%@", seed)
            return nil
        }
        let scale = format.scale
        let cropRect = CGRect(x: inWindow.minX * scale, y: inWindow.minY * scale,
                              width: inWindow.width * scale, height: inWindow.height * scale).integral
        let inside = cropRect.intersection(CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
        guard inside.width > 1, inside.height > 1, let cropped = cg.cropping(to: inside) else {
            NSLog("[ZControl] static material failed reason=crop seed=%@", seed)
            return nil
        }
        let frame = UIImage(cgImage: cropped, scale: scale, orientation: .up)
        let colors = distinctColors(frame)
        guard colors >= minimumColors else {
            NSLog("[ZControl] static material failed reason=blank colors=%d seed=%@", colors, seed)
            return nil
        }
        let input = CIImage(cgImage: cropped)
        guard let filter = CIFilter(name: "CIGaussianBlur") else {
            NSLog("[ZControl] static material failed reason=no-filter seed=%@", seed)
            return nil
        }
        filter.setValue(input, forKey: kCIInputImageKey)
        filter.setValue(blurRadius * scale, forKey: kCIInputRadiusKey)
        guard let blurredCI = filter.outputImage?.cropped(to: input.extent),
              let blurredCG = context.createCGImage(blurredCI, from: input.extent) else {
            NSLog("[ZControl] static material failed reason=no-output seed=%@", seed)
            return nil
        }
        let blurred = UIImage(cgImage: blurredCG, scale: scale, orientation: .up)
        let size = inWindow.size
        let image = UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            blurred.draw(in: CGRect(origin: .zero, size: size))
            tint.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
        }
        NSLog("[ZControl] static material ms=%.1f src=blur seed=%@ colors=%d",
              (CFAbsoluteTimeGetCurrent() - started) * 1000, seed, colors)
        return image
    }
}

/// The glass surface: a plain `UIView` with an image view underneath its content. No effect view anywhere, no effect to
/// toggle: the bitmap never changes while the surface is open (#W1539).
final class ZStaticGlassCard: UIView {
    /// Where callers put their rows, exactly like an effect view's `contentView`.
    let contentView = UIView()
    private let materialView = UIImageView()
    private let tint: UIColor
    private let light: Bool

    init(tint: UIColor, light: Bool = true) {
        self.tint = tint
        self.light = light
        super.init(frame: .zero)
        clipsToBounds = true
        layer.cornerCurve = .continuous
        materialView.image = ZStaticGlass.texture(tint: tint, light: light)
        materialView.contentMode = .scaleToFill
        materialView.isUserInteractionEnabled = false
        for view in [materialView, contentView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
            NSLayoutConstraint.activate([
                view.leadingAnchor.constraint(equalTo: leadingAnchor),
                view.trailingAnchor.constraint(equalTo: trailingAnchor),
                view.topAnchor.constraint(equalTo: topAnchor),
                view.bottomAnchor.constraint(equalTo: bottomAnchor)
            ])
        }
    }

    required init?(coder: NSCoder) { nil }

    /// The captured-and-blurred material for this surface (one per open).
    func applyMaterial(_ image: UIImage) { materialView.image = image }

    /// The granular fallback (also the default material of the small chrome).
    func applyTexture() { materialView.image = ZStaticGlass.texture(tint: tint, light: light) }
}
