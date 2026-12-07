import SwiftUI
import UIKit

/// The `-ZControlSelfTest 1` screen (#W382): a solid mock game with the normal `ZControlOverlay` on top, so the
/// simulator acceptance can drive the real control layer without a game. Nothing here is a special case inside the
/// overlay — it is initialised, laid out and hit-tested exactly like in a real session.
final class ZSelfTestViewController: UIViewController {
    private let mockGame = UIView()
    private var overlay: ZControlOverlay?
    private var guide: ZGuideView?
    private var guideRequested = false
    private var ready = false

    /// A minimal game: the overlay only reads `id` (for user defaults keys) and passes `profile` around.
    static var fakeGame: InstalledGame {
        let folder = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("zcontrol-selftest")
        let profile = GameProfile(ProfileId: "selftest", DisplayTitle: "Self test", EngineBuild: "SYS4438",
                                 CatalogTitle: "Self test", IdentityMatched: false, SaveSubdirectory: nil)
        return InstalledGame(folder: folder, root: folder, profile: profile)
    }

    /// The mock game's grey, 0.32 by default. `-ZSelfTestMockBrightness <0…1>` overrides it so the acceptance can measure
    /// the panel's contrast on a genuinely dark scene (0.12) as well as on the default light-ish grey; it is read only
    /// when the control self-test is on, and it changes nothing but this view's background (2026-12-07).
    static let mockBrightnessDefault: CGFloat = 0.32

    static func mockBrightness() -> CGFloat {
        let arguments = ProcessInfo.processInfo.arguments
        guard arguments.contains("-ZControlSelfTest"),
              let index = arguments.firstIndex(of: "-ZSelfTestMockBrightness") else {
            NSLog("[ZSelfTest] mock brightness=%.2f default", mockBrightnessDefault)
            return mockBrightnessDefault
        }
        let raw = index + 1 < arguments.count ? arguments[index + 1] : ""
        guard let parsed = Double(raw), parsed.isFinite else {
            NSLog("[ZSelfTest] mock brightness=%.2f default (bad value '%@')", mockBrightnessDefault, raw)
            return mockBrightnessDefault
        }
        let clamped = min(1, max(0, parsed))
        NSLog("[ZSelfTest] mock brightness=%.2f %@", clamped, clamped == parsed ? "argument" : "clamped")
        return CGFloat(clamped)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        // The acceptance runner waits for the app to idle; animations made the launch page take 87 s in the first run.
        if ProcessInfo.processInfo.arguments.contains("-ZControlSelfTest") {
            UIView.setAnimationsEnabled(false)
        }
        view.backgroundColor = UIColor(white: 0.18, alpha: 1)

        mockGame.backgroundColor = UIColor(white: Self.mockBrightness(), alpha: 1)
        mockGame.accessibilityIdentifier = "zcontrol.mockgame"
        mockGame.accessibilityLabel = "passthrough=0"
        mockGame.isUserInteractionEnabled = true
        mockGame.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(mockGame)
        NSLayoutConstraint.activate([
            mockGame.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            mockGame.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            mockGame.topAnchor.constraint(equalTo: view.topAnchor),
            mockGame.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        // Every tap that reaches the mock game means the overlay let it through.
        mockGame.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(mockTapped)))

        // The acceptance cannot feel a vibration, so the self-test counts them instead (#W486 2d).
        ZHitButton.haptics = ZHapticsSpy()
        let control = ZControlOverlay(host: self, game: Self.fakeGame, runtime: nil)
        control.accessibilityIdentifier = "zcontrol.overlay"
        view.addSubview(control)
        control.frame = view.bounds
        overlay = control
    }

    /// `-ZGuideSelfTest <path>` opens a guide on that image straight away, so the acceptance can drive
    /// collapse → wait → expand without picking a file by hand (#W515 hook 1).
    private func openGuideIfRequested() {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-ZGuideSelfTest"), index + 1 < arguments.count else { return }
        let path = arguments[index + 1]
        // `sample.pdf` is bundled with the app (the simulator cannot write into Documents), so a relative name resolves
        // against the bundle first (#W1164 3).
        var url: URL?
        if path.hasPrefix("/") {
            url = FileManager.default.fileExists(atPath: path) ? URL(fileURLWithPath: path) : nil
        } else {
            let name = (path as NSString).deletingPathExtension
            let ext = (path as NSString).pathExtension
            url = Bundle.main.url(forResource: name, withExtension: ext)
                ?? Bundle.main.url(forResource: name, withExtension: ext, subdirectory: "App")
        }
        guard let url else {
            NSLog("[ZGuide] selftest file missing: %@", path)
            return
        }
        let guide = ZGuideView(host: self, gameID: "selftest")
        guide.frame = view.bounds
        view.addSubview(guide)
        if url.pathExtension.lowercased() == "pdf" {
            guide.open(.pdf(url))
        } else {
            guide.open(.images([url]))
        }
        self.guide = guide
        NSLog("[ZGuide] selftest open %@", url.path)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if !guideRequested {
            guideRequested = true
            openGuideIfRequested()
            openSheetIfRequested()
            openPageCardIfRequested()
        }
    }

    /// `-ZPageCardSelfTest modifier|gamepad` opens each secondary page once, so a run terminates on a broken controller
    /// registration instead of the user finding it on a device (2026-12-07).
    private func openPageCardIfRequested() {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-ZPageCardSelfTest"), index + 1 < arguments.count else { return }
        let kind = arguments[index + 1]
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            self?.overlay?.openSheetForSelfTest(kind)
            NSLog("[ZControl] page card selftest %@", kind)
        }
    }

    /// `-ZSheetSelfTest modifier|gamepad` brings the secondary page on screen for a pixel scan (#W1016).
    private func openSheetIfRequested() {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-ZSheetSelfTest"), index + 1 < arguments.count else { return }
        let kind = arguments[index + 1]
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            self?.overlay?.openSheetForSelfTest(kind)
            NSLog("[ZControl] sheet selftest %@", kind)
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        overlay?.frame = view.bounds
        if !ready, view.bounds.width > view.bounds.height {
            ready = true
            NSLog("[ZControl] selftest ready bounds=%@", NSCoder.string(for: view.bounds))
        }
    }

    @objc private func mockTapped() {
        // The overlay counts both what it handed through and what the mock received; the probe publishes it.
        overlay?.noteMockTap()
        let count = overlay?.passthroughTaps ?? 0
        mockGame.accessibilityValue = "passthrough=\(count)"
        mockGame.accessibilityLabel = "passthrough=\(count)"
        NSLog("[ZControl] selftest mock tapped passthrough=%d", count)
    }
}

/// Hosts `ZSelfTestViewController` inside the SwiftUI app.
struct ZSelfTestView: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> ZSelfTestViewController { ZSelfTestViewController() }
    func updateUIViewController(_ controller: ZSelfTestViewController, context: Context) {}
}
