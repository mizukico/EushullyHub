import PDFKit
import UIKit

/// A PDF read as one continuous vertical column: every page is a cell in a single scroll view, pages are rendered only
/// while visible (plus one screen either side) and released again, the pinch zoom is anchored at the fingers, and the
/// reading position is a ratio of the content height so it restores exactly (#W1142 3).
final class ZPDFScrollView: UIScrollView, UIScrollViewDelegate {
    /// Called while scrolling with the reading position as a 0…1 ratio.
    var onScroll: ((CGFloat) -> Void)?

    private let document: PDFDocument
    private let container = UIView()
    private var pageViews: [UIImageView] = []
    private var pageRects: [CGRect] = []
    private var renderedScale: CGFloat = 0
    private var pageCount: Int { document.pageCount }

    init(document: PDFDocument) {
        self.document = document
        super.init(frame: .zero)
        self.delegate = self
        backgroundColor = .clear
        showsVerticalScrollIndicator = true
        contentInsetAdjustmentBehavior = .never
        minimumZoomScale = 1
        maximumZoomScale = 4
        bouncesZoom = true
        decelerationRate = .normal
        container.backgroundColor = .clear
        addSubview(container)

        pageViews = (0..<pageCount).map { _ in
            let view = UIImageView()
            view.contentMode = .scaleAspectFit
            view.backgroundColor = .clear
            container.addSubview(view)
            return view
        }
    }

    required init?(coder: NSCoder) { nil }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 1 else { return }
        layoutPages()
        renderVisiblePages()
    }

    /// Lays the pages out as one column at the current width. Called on every size change and on a zoom step.
    private func layoutPages() {
        let width = bounds.width / zoomScale
        guard width > 1 else { return }
        var y: CGFloat = 0
        var rects: [CGRect] = []
        rects.reserveCapacity(pageCount)
        for index in 0..<pageCount {
            guard let page = document.page(at: index) else { continue }
            let box = page.bounds(for: .mediaBox)
            let height = box.height > 0 ? width * box.height / box.width : width
            rects.append(CGRect(x: 0, y: y, width: width, height: height))
            y += height
        }
        pageRects = rects
        container.frame = CGRect(x: 0, y: 0, width: width, height: max(y, 1))
        contentSize = container.frame.size
        for (index, view) in pageViews.enumerated() where index < rects.count {
            view.frame = rects[index]
        }
    }

    /// Renders the visible pages and one screen either side; everything else is dropped, so a 500-page PDF costs three
    /// page bitmaps at a time.
    private func renderVisiblePages() {
        guard !pageRects.isEmpty else { return }
        let scale = zoomScale * UIScreen.main.scale
        if abs(scale - renderedScale) > 0.01 {
            renderedScale = scale
            for view in pageViews { view.image = nil }
        }
        let visible = CGRect(origin: contentOffset, size: bounds.size)
        let window = visible.insetBy(dx: 0, dy: -visible.height)
        for (index, view) in pageViews.enumerated() {
            guard index < pageRects.count else { continue }
            let rect = pageRects[index]
            if rect.intersects(window) {
                if view.image == nil { view.image = renderPage(index) }
            } else if view.image != nil {
                view.image = nil
            }
        }
    }

    private func renderPage(_ index: Int) -> UIImage? {
        guard let page = document.page(at: index) else { return nil }
        let box = page.bounds(for: .mediaBox)
        guard box.width > 0, box.height > 0 else { return nil }
        let target = pageRects[index].size
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = renderedScale > 0 ? renderedScale : UIScreen.main.scale
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: target, format: format)
        return renderer.image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: target))
            let cg = context.cgContext
            cg.saveGState()
            cg.translateBy(x: 0, y: target.height)
            cg.scaleBy(x: target.width / box.width, y: -target.height / box.height)
            page.draw(with: .mediaBox, to: cg)
            cg.restoreGState()
        }
    }

    // MARK: - Zoom

    func viewForZooming(in scrollView: UIScrollView) -> UIView? { container }

    func scrollViewDidZoom(_ scrollView: UIScrollView) {
        renderedScale = 0          // force a re-render at the new scale on the next pass
        layoutPages()
        renderVisiblePages()
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        let scrollable = max(1, contentSize.height - bounds.height)
        onScroll?(min(1, max(0, contentOffset.y / scrollable)))
        renderVisiblePages()
    }

    // MARK: - Position

    /// Restores a 0…1 reading position once the layout is final.
    func restore(ratio: CGFloat) {
        layoutIfNeeded()
        let scrollable = max(0, contentSize.height - bounds.height)
        setContentOffset(CGPoint(x: 0, y: scrollable * min(1, max(0, ratio))), animated: false)
        renderVisiblePages()
    }

    var currentRatio: CGFloat {
        let scrollable = max(1, contentSize.height - bounds.height)
        return min(1, max(0, contentOffset.y / scrollable))
    }
}
