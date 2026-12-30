import AppKit

/// The window of one screen. It lies above the system wallpaper and below the desktop icons.
final class Wallpaper {
    enum Spot {
        case pond(x: Double, y: Double)
        /// The clock and the info line, with an action where one is.
        case panel(InfoPanel.Action?)
    }

    let scene: PondScene
    private let window: NSWindow
    private let screenFrame: NSRect
    private let view: PondView

    var isVisible: Bool { window.occlusionState.contains(.visible) }

    init(screen: NSScreen, pixel: CGFloat) {
        screenFrame = screen.frame
        view = PondView(size: screen.frame.size, pixel: pixel, inset: Int((screen.visibleFrame.minX - screen.frame.minX) / pixel), colorSpace: screen.colorSpace)
        scene = view.scene

        window = NSWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)))
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        window.ignoresMouseEvents = true
        window.isReleasedWhenClosed = false
        window.hasShadow = false
        window.backgroundColor = NSColor(red: 16 / 255, green: 16 / 255, blue: 17 / 255, alpha: 1)
        window.contentView = view
    }

    func appear() { window.orderFrontRegardless() }

    func stepAside() { window.orderOut(nil) }

    func close() { window.close() }

    func drawPond() { view.drawPond() }

    func show(_ panel: InfoPanel) { view.show(panel) }

    /// Pond coordinates of a point on the desktop, or nil if it is on another screen.
    func pondPoint(_ point: NSPoint) -> (x: Double, y: Double)? {
        guard screenFrame.contains(point) else { return nil }
        return (Double((point.x - screenFrame.minX) / view.pixel), Double((screenFrame.maxY - point.y) / view.pixel))
    }

    /// Shows what a click at this point would reach. Nil while the pointer is somewhere else.
    func hover(_ point: NSPoint?) {
        let spot = point.flatMap { self.spot(at: $0) }
        if case .pond(let x, let y) = spot { scene.hover = (x, y) } else { scene.hover = nil }
        if case .panel(let action) = spot { view.highlight = action } else { view.highlight = nil }
    }

    func spot(at point: NSPoint) -> Spot? { pondPoint(point).map { view.spot(x: $0.x, y: $0.y) } }
}

extension PondView {
    func spot(x: Double, y: Double) -> Wallpaper.Spot {
        isPanel(x: x, y: y) ? .panel(panelAction(x: x, y: y)) : .pond(x: x, y: y)
    }
}
