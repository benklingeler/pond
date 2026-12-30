import AppKit
import SwiftUI

/// A small pond at the top of the settings that shows each change at once.
struct SettingsPreview: NSViewRepresentable {
    let settings: Settings
    let meeting: () -> Date?
    let setTown: () -> Void

    func makeNSView(context: Context) -> PreviewPond { PreviewPond(settings: settings, meeting: meeting, setTown: setTown) }
    func updateNSView(_ view: PreviewPond, context: Context) {}
}

final class PreviewPond: NSView {
    private static let framesPerSecond = 8.0

    private let settings: Settings
    private let meeting: () -> Date?
    private let setTown: () -> Void
    private var battery = Battery.read()
    private var batteryRead = Date.now
    private var pond: PondView?
    private var timer: Timer?
    private var pixelSize: Settings.PixelSize?
    private var wasSaving = false

    init(settings: Settings, meeting: @escaping () -> Date?, setTown: @escaping () -> Void) {
        self.settings = settings
        self.meeting = meeting
        self.setTown = setTown
        super.init(frame: .zero)
        clipsToBounds = true
        setAccessibilityElement(true)
        setAccessibilityRole(.image)
        setAccessibilityLabel("Preview of the pond")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("PreviewPond is only made in code") }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        timer?.invalidate()
        timer = nil
        guard window != nil else { return }
        let timer = Timer(timeInterval: 1 / Self.framesPerSecond, repeats: true) { [weak self] timer in
            guard let self else { return timer.invalidate() }
            MainActor.assumeIsolated { self.nextFrame() }
        }
        timer.tolerance = 0.03
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    override func layout() {
        super.layout()
        if pond?.frame.size != bounds.size { show() }
    }

    private func nextFrame() {
        if window?.occlusionState.contains(.visible) == true { show() }
    }

    /// Reads the settings each time, so nothing has to tell it about a change.
    private func show() {
        guard bounds.width > 0, bounds.height > 0 else { return }
        if pond?.frame.size != bounds.size || pixelSize != settings.pixelSize { build() }
        guard let pond else { return }
        let now = Date.now, scene = pond.scene
        if scene.ducks.count != settings.duckCount {
            scene.fillPond(with: (0..<settings.duckCount).map { _ in DuckCare() })
            // They start anywhere, so they get a moment to swim apart.
            for _ in 0..<40 { scene.step(1 / Self.framesPerSecond) }
            wasSaving = false
        }
        if settings.isSaving != wasSaving {
            wasSaving = settings.isSaving
            if wasSaving { scene.sleepAll() } else { scene.wakeAll() }
        }
        if now.timeIntervalSince(batteryRead) > 60 {
            battery = Battery.read()
            batteryRead = now
        }
        scene.apply(settings, now: now)
        if !settings.isSaving { scene.step(1 / Self.framesPerSecond) }
        pond.show(InfoPanel.make(now: now, settings: settings, meeting: settings.shows(.meeting) ? meeting() : nil, battery: battery, tones: scene.tones))
        pond.drawPond()
    }

    /// Half as large as on the desktop, so that the whole pond fits.
    private func build() {
        pond?.removeFromSuperview()
        let pond = PondView(size: bounds.size, pixel: CGFloat(settings.pixelSize.rawValue) / 2, inset: 0, colorSpace: window?.screen?.colorSpace)
        addSubview(pond)
        self.pond = pond
        pixelSize = settings.pixelSize
    }

    override func mouseUp(with event: NSEvent) {
        guard let pond else { return }
        let point = convert(event.locationInWindow, from: nil)
        guard bounds.contains(point) else { return }
        switch pond.spot(x: Double(point.x / pond.pixel), y: Double((bounds.height - point.y) / pond.pixel)) {
        case .panel(.setTown): setTown()
        case .panel(.toggleSaver): settings.isSaving.toggle()
        case .panel(nil): break
        case .pond(let x, let y): if !settings.isSaving { pond.scene.click(x: x, y: y) }
        }
    }
}
