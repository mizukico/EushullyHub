import UIKit
import CoreImage

/// Static frosted material (#W1539): every glass surface is a plain `UIView` with an image, never a `effect view`.
///
/// The live blur class keeps its own backdrop/offscreen compositing machinery even with `effect == nil`, so 0.5.29 never
/// actually removed that cost. Here the material is one bitmap: captured once when the surface opens, blurred once,
/// tinted once; scrolling, dragging and sitting touch nothing.
enum ZStaticGlass {
    private static let context = CIContext(options: [.useSoftwareRenderer: false])
    private static let nineCache = NSCache<NSString, UIImage>()
    /// The ZS material's blur radius in points; CoreImage works in pixels, so it is scaled by the screen.
    private static let blurRadius: CGFloat = 14

    /// A stretchable tinted material for the small chrome (bar, menu, buttons): the measured 0.5.29 contribution, white
    /// 0.79 on light and black 0.67 on the dark chrome, plus the caller's tint. No blur: it is 32 pt of solid wash.
    static func ninePart(tint: UIColor, light: Bool) -> UIImage {
        let key = "nine-\(light ? "l" : "d")-\(tint.description)" as NSString
        if let hit = nineCache.object(forKey: key) { return hit }
        let side: CGFloat = 32
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = false
        let image = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { _ in
            (light ? UIColor.white : UIColor.black).withAlphaComponent(light ? 0.79 : 0.67).setFill()
            UIRectFill(CGRect(x: 0, y: 0, width: side, height: side))
            tint.setFill()
            UIRectFill(CGRect(x: 0, y: 0, width: side, height: side))
        }
        let stretched = image.resizableImage(withCapInsets: .zero, resizingMode: .stretch)
        nineCache.setObject(stretched, forKey: key)
        return stretched
    }

    /// One capture of `rect` (in `host`'s coordinate space), blurred once and tinted: the surface's frozen material.
    /// `UIScreen.snapshotView` is the render server's composite, the only snapshot that contains the game's GL layer.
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
        let shot = window.screen.snapshotView(afterScreenUpdates: false)
        guard shot.bounds.width > 0, shot.bounds.height > 0 else {
            NSLog("[ZControl] static material failed reason=empty-shot seed=%@", seed)
            return nil
        }
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = window.screen.scale
        format.opaque = false
        let size = inWindow.size
        let frame = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            shot.drawHierarchy(in: CGRect(x: -inWindow.minX, y: -inWindow.minY,
                                          width: shot.bounds.width, height: shot.bounds.height),
                               afterScreenUpdates: false)
        }
        guard let cg = frame.cgImage else {
            NSLog("[ZControl] static material failed reason=no-cgimage seed=%@", seed)
            return nil
        }
        let input = CIImage(cgImage: cg)
        guard let filter = CIFilter(name: "CIGaussianBlur") else {
            NSLog("[ZControl] static material failed reason=no-filter seed=%@", seed)
            return nil
        }
        filter.setValue(input, forKey: kCIInputImageKey)
        filter.setValue(blurRadius * format.scale, forKey: kCIInputRadiusKey)
        guard let blurredCI = filter.outputImage?.cropped(to: input.extent),
              let blurredCG = context.createCGImage(blurredCI, from: input.extent) else {
            NSLog("[ZControl] static material failed reason=no-output seed=%@", seed)
            return nil
        }
        let blurred = UIImage(cgImage: blurredCG, scale: format.scale, orientation: .up)
        let image = UIGraphicsImageRenderer(size: size, format: format).image { context in
            blurred.draw(in: CGRect(origin: .zero, size: size))
            tint.setFill()
            context.fill(CGRect(origin: .zero, size: size))
        }
        NSLog("[ZControl] static material ms=%.1f src=blur cache=miss seed=%@",
              (CFAbsoluteTimeGetCurrent() - started) * 1000, seed)
        return image
    }
}

/// The glass surface: a plain `UIView` with an image view underneath its content. No `effect view` anywhere, no
/// effect to toggle: the bitmap never changes while the surface is open (#W1539).
final class ZStaticGlassCard: UIView {
    /// Where callers put their rows, exactly like the effect view's `contentView`.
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
        materialView.image = ZStaticGlass.ninePart(tint: tint, light: light)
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

    /// The flat wash, used while a popup fades in or out so the animation never composites a texture per frame.
    func setFlat(_ flat: Bool) {
        materialView.image = flat ? nil : ZStaticGlass.ninePart(tint: tint, light: light)
    }
}
