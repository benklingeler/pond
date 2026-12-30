import AppKit

/// The window of one screen. It lies above the system wallpaper and below the desktop icons.
final class Wallpaper {
    let scene: PondScene
    private let window: NSWindow
    private let screenFrame: NSRect
    private let colorSpace: CGColorSpace?
    private let pondLayer = CALayer()
    private let panelLayer = CALayer()
    private let panelOrigin: (x: Int, y: Int)
    private var panel: InfoPanel?
    private var panelAreas: [(x: Range<Int>, action: InfoPanel.Action)] = []

    /// Points per pixel, the same for the pond, the text and the icons on every screen.
    static let pixel: CGFloat = 3

    var isVisible: Bool { window.occlusionState.contains(.visible) }

    init(screen: NSScreen) {
        screenFrame = screen.frame
        colorSpace = screen.colorSpace?.cgColorSpace
        let pixel = Self.pixel, inset = Int((screen.visibleFrame.minX - screen.frame.minX) / pixel)
        scene = PondScene(
            width: Int((screen.frame.width / pixel).rounded(.up)), height: Int((screen.frame.height / pixel).rounded(.up)), leftEdge: inset)
        panelOrigin = Self.panelOrigin(scene: scene, inset: inset)

        window = NSWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)))
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        window.ignoresMouseEvents = true
        window.isReleasedWhenClosed = false
        window.hasShadow = false
        window.backgroundColor = NSColor(red: 16 / 255, green: 16 / 255, blue: 17 / 255, alpha: 1)

        let view = NSView(frame: NSRect(origin: .zero, size: screen.frame.size))
        let root = CALayer()
        root.isGeometryFlipped = true
        view.layer = root
        view.wantsLayer = true
        for layer in [pondLayer, panelLayer] {
            layer.magnificationFilter = .nearest
            layer.anchorPoint = .zero
            root.addSublayer(layer)
        }
        pondLayer.isOpaque = true
        pondLayer.bounds.size = CGSize(width: CGFloat(scene.width) * pixel, height: CGFloat(scene.height) * pixel)
        panelLayer.position = CGPoint(x: CGFloat(panelOrigin.x) * pixel, y: CGFloat(panelOrigin.y) * pixel)
        window.contentView = view
    }

    func appear() { window.orderFrontRegardless() }

    func stepAside() { window.orderOut(nil) }

    static func panelOrigin(scene: PondScene, inset: Int) -> (x: Int, y: Int) {
        (inset + 20, Int(scene.waterline(0)) - 24 - InfoPanel.height)
    }

    func close() { window.close() }

    func drawPond() { set(scene.render(), on: pondLayer) }

    func show(_ panel: InfoPanel) {
        guard panel != self.panel else { return }
        self.panel = panel
        let (canvas, areas) = panel.render()
        panelAreas = areas
        set(canvas, on: panelLayer) {
            self.panelLayer.bounds.size = CGSize(width: CGFloat(canvas.width) * Self.pixel, height: CGFloat(canvas.height) * Self.pixel)
        }
    }

    private func set(_ canvas: Canvas, on layer: CALayer, resize: () -> Void = {}) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        resize()
        layer.contents = canvas.image(space: colorSpace, isOpaque: layer.isOpaque)
        CATransaction.commit()
    }

    /// Pond coordinates of a point on the desktop, or nil if it is on another screen.
    func pondPoint(_ point: NSPoint) -> (x: Double, y: Double)? {
        guard screenFrame.contains(point) else { return nil }
        return (Double((point.x - screenFrame.minX) / Self.pixel), Double((screenFrame.maxY - point.y) / Self.pixel))
    }

    func panelAction(at point: NSPoint) -> InfoPanel.Action? {
        guard let spot = pondPoint(point) else { return nil }
        let x = Int(spot.x) - panelOrigin.x, y = Int(spot.y) - panelOrigin.y
        guard (InfoPanel.height - Icon.size - 3...InfoPanel.height + 3).contains(y) else { return nil }
        return panelAreas.first { $0.x.contains(x) }?.action
    }
}
