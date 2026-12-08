import UIKit

/// Pre-rendered glass. A `UIVisualEffectView` composites its blur on every appearance; rendering the same look once into
/// a nine-part image and stretching it costs one image draw (#W1161 2).
enum ZGlassAssets {
    private static let cacheDirectory: URL = {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let directory = base.appendingPathComponent("ZControlGlass", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }()

    private static var memory: [String: UIImage] = [:]

    /// Bumped whenever the compositing changes. The disk cache is keyed by it, so an older, more transparent PNG can never
    /// be loaded again after an update (device report, 2026-12-08: the calibrated asset was never used because the cache
    /// key had not changed).
    static let version = 3
    private static let versionKey = "zcontrol.glass.version"

    /// A stretched, pre-rendered glass card. Only the four corners and the edges are unique, so one small asset serves
    /// every card size. `light` picks the light or the dark material, and the cache key carries it, so a card can never
    /// pick up the other variant's bitmap from memory or from the disk cache.
    static func card(tint: UIColor, radius: CGFloat, light: Bool,
                     style: UIBlurEffect.Style? = nil, scale: CGFloat = UIScreen.main.scale) -> UIImage {
        let effectStyle: UIBlurEffect.Style = style ?? (light ? .systemUltraThinMaterialLight : .systemChromeMaterialDark)
        let styleTag: String
        switch effectStyle {
        case .systemUltraThinMaterialLight: styleTag = "ultraThinLight"
        case .systemChromeMaterialDark: styleTag = "chromeDark"
        case .systemMaterialLight: styleTag = "materialLight"
        case .systemMaterialDark: styleTag = "materialDark"
        case .systemThinMaterialLight: styleTag = "thinLight"
        default: styleTag = "s\(effectStyle.rawValue)"
        }
        let key = "v\(version)-\(light ? "light" : "dark")-\(styleTag)-\(Int(radius))-\(scale)"
        if let cached = memory[key] { return cached }

        let url = cacheDirectory.appendingPathComponent("\(key).png")
        let insets = UIEdgeInsets(top: radius + 1, left: radius + 1, bottom: radius + 1, right: radius + 1)
        if let data = try? Data(contentsOf: url), let image = UIImage(data: data, scale: scale) {
            // A decoded PNG carries no cap insets: returning it as it is made the nine-slice a plain image, so every
            // surface stretched its rounded corners into one big white ring after the app was reopened (device report,
            // 2026-12-08). The insets have to be re-applied on the cache path too.
            let stretched = image.resizableImage(withCapInsets: insets, resizingMode: .stretch)
            memory[key] = stretched
            return stretched
        }

        // Render a probe just larger than the corner radius; cap insets keep the corners crisp when stretched. The probe
        // must leave a real centre strip: with side = 2r+2 the centre was zero points wide, which is the degenerate case
        // that stretched a corner arc across the whole card.
        let side = radius * 2 + 8
        let size = CGSize(width: side, height: side)
        let renderer = UIGraphicsImageRenderer(size: size, format: {
            let format = UIGraphicsImageRendererFormat.default()
            format.scale = scale
            format.opaque = false
            return format
        }())
        let started = CFAbsoluteTimeGetCurrent()
        let image = renderer.image { context in
            let rect = CGRect(origin: .zero, size: size)
            // A UIVisualEffectView composites its blur in the system, not in layer.render(in:), so rendering one into an
            // asset captured only its tint and the card came out far too transparent (device report, 2026-12-08). The
            // material is approximated by its measured contribution instead: white 51 % for the light frosted styles,
            // black 55 % for the dark chrome one, and the caller tint goes on top.
            // Calibrated so the composite is 0.85: 1-(1-0.79)(1-0.30)=0.853 for the light surfaces, and
            // 1-(1-0.67)(1-0.55)=0.852 for the dark chrome one (user, 2026-12-08: still too transparent at 0.659).
            let material: CGFloat = light ? 0.79 : 0.67
            (light ? UIColor.white : UIColor.black).withAlphaComponent(material).setFill()
            let materialPath = UIBezierPath(roundedRect: rect, cornerRadius: radius)
            materialPath.fill()
            _ = effectStyle

            let fill = UIBezierPath(roundedRect: rect, cornerRadius: radius)
            tint.setFill()
            fill.fill()

            // A cool-white edge, drawn into the asset so no runtime border layer is needed.
            let stroke = UIBezierPath(roundedRect: rect.insetBy(dx: 0.5, dy: 0.5), cornerRadius: radius)
            stroke.lineWidth = 1
            UIColor(white: 1, alpha: 0.55).setStroke()
            stroke.stroke()
        }
        let stretched = image.resizableImage(withCapInsets: insets, resizingMode: .stretch)
        memory[key] = stretched
        if let data = image.pngData() {
            try? data.write(to: url)
        }
        NSLog("[ZControl] glass asset rendered key=%@ size=%.0fx%.0f ms=%.1f", key, size.width, size.height,
              (CFAbsoluteTimeGetCurrent() - started) * 1000)
        return stretched
    }

    /// Drops the cache once per version, so a changed composite is actually regenerated.
    static func clearDiskCacheIfVersionChanged() {
        let stored = UserDefaults.standard.integer(forKey: versionKey)
        guard stored != version else { return }
        clearDiskCache()
        UserDefaults.standard.set(version, forKey: versionKey)
        NSLog("[ZControl] glass cache cleared version=%d was=%d", version, stored)
    }

    /// Deletes the on-disk cache (called when the app updates).
    static func clearDiskCache() {
        try? FileManager.default.removeItem(at: cacheDirectory)
        try? FileManager.default.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
        memory.removeAll()
    }
}

/// A card backed by the pre-rendered asset: content is added to it like a `UIVisualEffectView.contentView`.
final class ZGlassCardView: UIView {
    let contentView: UIView = UIView()
    private let background = UIImageView()

    init(tint: UIColor, radius: CGFloat, light: Bool = false, style: UIBlurEffect.Style? = nil) {
        super.init(frame: .zero)
        clipsToBounds = true
        background.image = ZGlassAssets.card(tint: tint, radius: radius, light: light, style: style)
        background.translatesAutoresizingMaskIntoConstraints = false
        addSubview(background)
        contentView.backgroundColor = .clear
        contentView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(contentView)
        NSLayoutConstraint.activate([
            background.leadingAnchor.constraint(equalTo: leadingAnchor),
            background.trailingAnchor.constraint(equalTo: trailingAnchor),
            background.topAnchor.constraint(equalTo: topAnchor),
            background.bottomAnchor.constraint(equalTo: bottomAnchor),
            contentView.leadingAnchor.constraint(equalTo: leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: trailingAnchor),
            contentView.topAnchor.constraint(equalTo: topAnchor),
            contentView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }

    required init?(coder: NSCoder) { nil }
}
