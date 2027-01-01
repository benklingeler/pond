import AppKit

/// Shows a pond and its info panel, each as a small picture that the screen scales up without smoothing.
final class PondView: NSView {
    let scene: PondScene
    /// Points per pixel, the same for the pond, the text and the icons.
    let pixel: CGFloat
    private let colorSpace: CGColorSpace?
    private let pondLayer = CALayer()
    private let panelLayer = CALayer()
    private let panelOrigin: (x: Int, y: Int)
    private var panel: InfoPanel?
    private var panelWidth = 0
    private var panelAreas: [(x: Range<Int>, action: InfoPanel.Action)] = []

    /// `inset` is the width of the Dock on the left, in pixels of the pond.
    init(size: NSSize, pixel: CGFloat, inset: Int, colorSpace: NSColorSpace?) {
        self.pixel = pixel
        self.colorSpace = colorSpace?.cgColorSpace
        scene = PondScene(width: Int((size.width / pixel).rounded(.up)), height: Int((size.height / pixel).rounded(.up)), leftEdge: inset)
        panelOrigin = InfoPanel.origin(scene: scene, inset: inset)
        super.init(frame: NSRect(origin: .zero, size: size))

        let root = CALayer()
        root.isGeometryFlipped = true
        layer = root
        wantsLayer = true
        for layer in [pondLayer, panelLayer] {
            layer.magnificationFilter = .nearest
            layer.anchorPoint = .zero
            root.addSublayer(layer)
        }
        pondLayer.isOpaque = true
        pondLayer.bounds.size = CGSize(width: CGFloat(scene.width) * pixel, height: CGFloat(scene.height) * pixel)
        panelLayer.position = CGPoint(x: CGFloat(panelOrigin.x) * pixel, y: CGFloat(panelOrigin.y) * pixel)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("PondView is only made in code") }

    func drawPond() { set(scene.render(), on: pondLayer) }

    /// The entry under the pointer.
    var highlight: InfoPanel.Action? { didSet { if highlight != oldValue { drawPanel() } } }

    func show(_ panel: InfoPanel) {
        guard panel != self.panel else { return }
        self.panel = panel
        drawPanel()
    }

    private func drawPanel() {
        guard let (canvas, areas) = panel?.render(highlight: highlight) else { return }
        panelAreas = areas
        panelWidth = canvas.width
        scene.infoEnd = Double(panelOrigin.x + panelWidth)
        set(canvas, on: panelLayer) {
            self.panelLayer.bounds.size = CGSize(width: CGFloat(canvas.width) * self.pixel, height: CGFloat(canvas.height) * self.pixel)
        }
    }

    private func set(_ canvas: Canvas, on layer: CALayer, resize: () -> Void = {}) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        resize()
        layer.contents = canvas.image(space: colorSpace, isOpaque: layer.isOpaque)
        CATransaction.commit()
    }

    /// Includes a small margin, so that a click just beside a word does not end in the pond.
    func isPanel(x: Double, y: Double) -> Bool {
        let x = Int(x) - panelOrigin.x, y = Int(y) - panelOrigin.y
        return (-6..<panelWidth + 6).contains(x) && (-6..<InfoPanel.height + 6).contains(y)
    }

    func panelAction(x: Double, y: Double) -> InfoPanel.Action? {
        guard Int(y) - panelOrigin.y > InfoPanel.height - Icon.size - 6 else { return nil }
        return panelAreas.first { $0.x.contains(Int(x) - panelOrigin.x) }?.action
    }
}
