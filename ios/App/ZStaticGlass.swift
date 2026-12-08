import UIKit
import CoreImage

/// Static frosted material (#W1539/#W1542/#W1662): every glass surface is a plain `UIView` with an image, never an effect
/// view.
///
/// The material is captured once when the surface opens and then never changes. The capture has to run on the main thread
/// (`drawHierarchy(afterScreenUpdates: true)` is the only client-side path that returns the game's GL content), so it is
/// kept as small as possible: only the surface's own rectangle is drawn, not the whole window. The expensive half - the
/// Gaussian blur - runs off the main thread on a one-third-resolution copy, and the surface shows the granular texture
/// until the blurred frame arrives, so a menu never waits for its material.
enum ZStaticGlass {
    private static let context = CIContext(options: [.useSoftwareRenderer: false])
    private static let textureCache = NSCache<NSString, UIImage>()
    /// The ZS material's blur radius in points; CoreImage works in pixels.
    private static let blurRadius: CGFloat = 14
    /// The blur runs on a copy this much smaller in each dimension: one ninth of the pixels at the same visible radius.
    static let downsample: CGFloat = 3
    /// A frame with fewer distinct colours than this is flat (a solid colour gives 1-2): treat it as a blank capture.
    private static let minimumColors = 8

    /// One main-thread capture: the surface's rectangle only, plus the distinct-colour count that proves it is a real frame.
    struct Shot {
        let image: UIImage
        let colors: Int
        let ms: Double
    }

    /// A granular fallback material: tint over fine noise, tiled, so a failed capture still reads as frosted glass instead
    /// of a solid block. It is also the placeholder shown while the blur runs.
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

    /// Distinct colour count of a 32×32 downsample: 1-2 for a solid colour, dozens for a real scene.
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

    /// Main thread, one pass: draw only `rect` of the window. `afterScreenUpdates: true` forces the render pass that makes
    /// the game's GL content appear; a detached snapshot view drawn without it comes back blank (#W1542).
    static func capture(rect: CGRect, host: UIView, seed: String) -> Shot? {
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
        let image = UIGraphicsImageRenderer(size: inWindow.size, format: format).image { ctx in
            // The rect is in window coordinates; shift the context so its origin lands at the image's origin.
            ctx.cgContext.translateBy(x: -inWindow.minX, y: -inWindow.minY)
            window.drawHierarchy(in: inWindow, afterScreenUpdates: true)
        }
        let colors = distinctColors(image)
        guard colors >= minimumColors else {
            NSLog("[ZControl] static material failed reason=blank colors=%d seed=%@", colors, seed)
            return nil
        }
        return Shot(image: image, colors: colors, ms: (CFAbsoluteTimeGetCurrent() - started) * 1000)
    }

    /// Off the main thread: one-third copy, blur, tint, scale back up to the surface's size.
    static func blurMaterial(from image: UIImage, size: CGSize, tint: UIColor, scale: CGFloat) -> UIImage? {
        guard let cg = image.cgImage else { return nil }
        let smallSize = CGSize(width: max(1, image.size.width / downsample),
                               height: max(1, image.size.height / downsample))
        let smallFormat = UIGraphicsImageRendererFormat.default()
        smallFormat.scale = 1
        smallFormat.opaque = true
        let small = UIGraphicsImageRenderer(size: smallSize, format: smallFormat).image { _ in
            image.draw(in: CGRect(origin: .zero, size: smallSize))
        }
        guard let smallCG = small.cgImage else { return nil }
        let input = CIImage(cgImage: smallCG)
        guard let filter = CIFilter(name: "CIGaussianBlur") else {
            NSLog("[ZControl] static material failed reason=no-filter")
            return nil
        }
        filter.setValue(input, forKey: kCIInputImageKey)
        filter.setValue(blurRadius * (scale / downsample), forKey: kCIInputRadiusKey)
        guard let blurredCI = filter.outputImage?.cropped(to: input.extent),
              let blurredCG = context.createCGImage(blurredCI, from: input.extent) else {
            NSLog("[ZControl] static material failed reason=no-output")
            return nil
        }
        let blurred = UIImage(cgImage: blurredCG, scale: 1, orientation: .up)
        let outFormat = UIGraphicsImageRendererFormat.default()
        outFormat.scale = scale
        outFormat.opaque = true
        return UIGraphicsImageRenderer(size: size, format: outFormat).image { ctx in
            blurred.draw(in: CGRect(origin: .zero, size: size))
            tint.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
        }
    }
}

/// The glass surface: a plain `UIView` with an image view underneath its content. No effect view anywhere, no effect to
/// toggle: the bitmap never changes while the surface is open (#W1539).
final class ZStaticGlassCard: UIView {
    /// Where callers put their rows, exactly like an effect view's `contentView`.
    let contentView = UIView()
    private let materialView = UIImageView()
    private var liveFallback: UIView?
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

    /// The granular texture: the placeholder while the blur runs, and the fallback when the capture is not usable.
    func applyTexture() { materialView.image = ZStaticGlass.texture(tint: tint, light: light) }

    /// A live glass kept hidden behind the bitmap: if the capture cannot produce a trustworthy frame, the card falls back
    /// to the 0.5.28 material instead of showing a flat wash (#W1542/#W1673). Never visible otherwise, so it costs nothing.
    func installLiveFallback(_ view: UIView) {
        liveFallback?.removeFromSuperview()
        view.isHidden = true
        view.isUserInteractionEnabled = false
        view.translatesAutoresizingMaskIntoConstraints = false
        insertSubview(view, belowSubview: contentView)
        NSLayoutConstraint.activate([
            view.leadingAnchor.constraint(equalTo: leadingAnchor),
            view.trailingAnchor.constraint(equalTo: trailingAnchor),
            view.topAnchor.constraint(equalTo: topAnchor),
            view.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
        liveFallback = view
    }

    /// Shows the live fallback if this surface has one; returns whether it did.
    @discardableResult
    func showLiveFallback() -> Bool {
        guard let liveFallback else { return false }
        liveFallback.isHidden = false
        return true
    }
}
