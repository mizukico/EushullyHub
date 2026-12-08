import UIKit

/// Pre-rendered glass (W1467): the material is painted once into a nine-part image and pasted, so no blur pipeline runs when
/// a card appears. Only the material implementation differs from the live-blur build — the layout is untouched.
enum ZGlassAssets {
    /// Bumped whenever the composite changes: the key carries it, so an old PNG can never be reused.
    static let version = 4
    private static let versionKey = "zcontrol.glass.version"

    private static let cacheDirectory: URL = {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let directory = base.appendingPathComponent("ZControlGlass", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }()

    private static var memory: [String: UIImage] = [:]

    /// A stretched, pre-rendered glass card. The material is approximated by its measured contribution (white 79 % for the
    /// light frosted look, black 67 % for the dark chrome one) and the caller tint goes on top.
    static func card(tint: UIColor, radius: CGFloat, light: Bool,
                     style: UIBlurEffect.Style? = nil, scale: CGFloat = UIScreen.main.scale) -> UIImage {
        let effectStyle: UIBlurEffect.Style = style ?? (light ? .systemUltraThinMaterialLight : .systemChromeMaterialDark)
        let styleTag: String
        switch effectStyle {
        case .systemUltraThinMaterialLight: styleTag = "ultraThinLight"
        case .systemChromeMaterialDark: styleTag = "chromeDark"
        case .systemMaterialLight: styleTag = "materialLight"
        case .systemMaterialDark: styleTag = "materialDark"
        default: styleTag = "s\(effectStyle.rawValue)"
        }
        let key = "v\(version)-\(light ? "light" : "dark")-\(styleTag)-\(Int(radius))-\(scale)"
        if let cached = memory[key] { return cached }

        let insets = UIEdgeInsets(top: radius + 1, left: radius + 1, bottom: radius + 1, right: radius + 1)
        let url = cacheDirectory.appendingPathComponent("\(key).png")
        if let data = try? Data(contentsOf: url), let image = UIImage(data: data, scale: scale) {
            // A decoded PNG carries no cap insets: they have to be re-applied or the corners stretch into one big ring.
            let stretched = image.resizableImage(withCapInsets: insets, resizingMode: .stretch)
            memory[key] = stretched
            return stretched
        }

        // The probe leaves a real centre strip (side = 2r + 8); a zero-width centre is the degenerate case that stretched a
        // corner arc across the whole card.
        let side = radius * 2 + 8
        let size = CGSize(width: side, height: side)
        let renderer = UIGraphicsImageRenderer(size: size, format: {
            let format = UIGraphicsImageRendererFormat.default()
            format.scale = scale
            format.opaque = false
            return format
        }())
        let image = renderer.image { context in
            let rect = CGRect(origin: .zero, size: size)
            let material: CGFloat = light ? 0.79 : 0.67
            let path = UIBezierPath(roundedRect: rect, cornerRadius: radius)
            (light ? UIColor.white : UIColor.black).withAlphaComponent(material).setFill()
            path.fill()
            tint.setFill()
            path.fill()
            let stroke = UIBezierPath(roundedRect: rect.insetBy(dx: 0.5, dy: 0.5), cornerRadius: radius)
            stroke.lineWidth = 1
            UIColor(white: 1, alpha: 0.55).setStroke()
            stroke.stroke()
        }
        let stretched = image.resizableImage(withCapInsets: insets, resizingMode: .stretch)
        memory[key] = stretched
        if let data = image.pngData() { try? data.write(to: url) }
        return stretched
    }

    /// Drops the cache once per version, so a changed composite is actually regenerated.
    static func clearDiskCacheIfVersionChanged() {
        let stored = UserDefaults.standard.integer(forKey: versionKey)
        guard stored != version else { return }
        try? FileManager.default.removeItem(at: cacheDirectory)
        try? FileManager.default.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
        memory.removeAll()
        UserDefaults.standard.set(version, forKey: versionKey)
        NSLog("[ZControl] glass cache cleared version=%d was=%d", version, stored)
    }
}

/// A card backed by the pre-rendered asset. It stays a `UIVisualEffectView` so the existing type-level code (flattening,
/// cached card, panel) keeps compiling, but it is created with `effect: nil`, so no blur pipeline ever runs (W1467).
final class ZGlassCardView: UIVisualEffectView {
    private let background = UIImageView()

    init(tint: UIColor, radius: CGFloat, light: Bool = false, style: UIBlurEffect.Style? = nil) {
        super.init(effect: nil)
        clipsToBounds = true
        background.image = ZGlassAssets.card(tint: tint, radius: radius, light: light, style: style)
        background.translatesAutoresizingMaskIntoConstraints = false
        contentView.insertSubview(background, at: 0)
        NSLayoutConstraint.activate([
            background.leadingAnchor.constraint(equalTo: leadingAnchor),
            background.trailingAnchor.constraint(equalTo: trailingAnchor),
            background.topAnchor.constraint(equalTo: topAnchor),
            background.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }

    required init?(coder: NSCoder) { nil }

    /// Replaces the pre-rendered asset with a captured-and-blurred bitmap (W1467 snapshot path). Cheap: one image swap.
    func setMaterialImage(_ image: UIImage) {
        background.image = image
    }
}