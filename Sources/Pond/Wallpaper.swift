import AppKit

/// The window of one screen. It lies above the system wallpaper and below the desktop icons.
final class Wallpaper {
    let scene: PondScene
    private let window: NSWindow
    private let screenFrame: NSRect
    private let pixel: CGFloat
    private let pondLayer = CALayer()
    private let panelLayer = CALayer()
    private let panelOrigin: CGPoint
    private var panel: InfoPanel?
    private var panelAreas: [(x: Range<Int>, action: InfoPanel.Action)] = []

    /// Points per pond pixel, so every screen is about 512 pixels wide.
    static func pixelSize(for width: CGFloat) -> CGFloat { max(2, (width / 512).rounded()) }

    var isVisible: Bool { window.occlusionState.contains(.visible) }

    init(screen: NSScreen) {
        screenFrame = screen.frame
        pixel = Self.pixelSize(for: screen.frame.width)
        let inset = (screen.visibleFrame.minX - screen.frame.minX) / pixel
        scene = PondScene(
            width: Int((screen.frame.width / pixel).rounded(.up)), height: Int((screen.frame.height / pixel).rounded(.up)), leftEdge: Int(inset))
        panelOrigin = Self.panelOrigin(scene: scene, inset: inset, pixel: pixel)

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
        panelLayer.position = panelOrigin
        window.contentView = view
        window.orderFrontRegardless()
    }

    static func panelOrigin(scene: PondScene, inset: CGFloat, pixel: CGFloat) -> CGPoint {
        let bottom = CGFloat(scene.waterline(0)).rounded() - 22
        return CGPoint(x: ((inset + 14) * pixel).rounded(), y: bottom * pixel - CGFloat(InfoPanel.height))
    }

    func close() { window.close() }

    func drawPond() { set(scene.render(), on: pondLayer) }

    func show(_ panel: InfoPanel) {
        guard panel != self.panel else { return }
        self.panel = panel
        let (canvas, areas) = panel.render()
        panelAreas = areas
        set(canvas, on: panelLayer) {
            self.panelLayer.bounds.size = CGSize(width: canvas.width, height: canvas.height)
        }
    }

    private func set(_ canvas: Canvas, on layer: CALayer, resize: () -> Void = {}) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        resize()
        layer.contents = canvas.image()
        CATransaction.commit()
    }

    /// Pond coordinates of a point on the desktop, or nil if it is on another screen.
    func pondPoint(_ point: NSPoint) -> (x: Double, y: Double)? {
        guard screenFrame.contains(point) else { return nil }
        return (Double((point.x - screenFrame.minX) / pixel), Double((screenFrame.maxY - point.y) / pixel))
    }

    func panelAction(at point: NSPoint) -> InfoPanel.Action? {
        let x = point.x - screenFrame.minX - panelOrigin.x, y = screenFrame.maxY - point.y - panelOrigin.y
        guard y >= CGFloat(InfoPanel.height - Icon.size - 6), y <= CGFloat(InfoPanel.height + 6) else { return nil }
        return panelAreas.first { $0.x.contains(Int(x)) }?.action
    }
}
