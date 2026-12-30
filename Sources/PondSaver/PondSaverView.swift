import ScreenSaver

/// The pond as a screen saver. It reads the settings, the ducks and the weather that the Pond app has saved, and changes
/// none of them.
@objc(PondSaverView)
final class PondSaverView: ScreenSaverView {
    private static let framesPerSecond = 8.0

    private var pond: PondView?
    private var settings = Settings(values: [:])
    private var timer: Timer?
    private var minute = -1
    private var nextSurprise = 15.0

    override init?(frame: NSRect, isPreview: Bool) {
        super.init(frame: frame, isPreview: isPreview)
        wantsLayer = true
        // macOS keeps old screen savers alive and does not always tell them to stop, so Pond listens for the end itself.
        for name in ["com.apple.screensaver.willstop", "com.apple.screensaver.didstop"] {
            DistributedNotificationCenter.default().addObserver(self, selector: #selector(stopTimer), name: Notification.Name(name), object: nil)
        }
    }

    required init?(coder: NSCoder) { super.init(coder: coder) }

    override var hasConfigureSheet: Bool { false }
    override var configureSheet: NSWindow? { nil }

    override func startAnimation() {
        super.startAnimation()
        guard timer == nil else { return }
        buildPond()
        // Its own timer, because macOS does not call `animateOneFrame` reliably.
        let timer = Timer(timeInterval: 1 / Self.framesPerSecond, target: self, selector: #selector(nextFrame), userInfo: nil, repeats: true)
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    override func stopAnimation() {
        super.stopAnimation()
        stopTimer()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil { stopTimer() }
    }

    @objc private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    private func buildPond() {
        readSettings()
        pond?.removeFromSuperview()
        guard bounds.width > 40, bounds.height > 40 else { return pond = nil }
        // The preview in System Settings is a small window, so it shows the same pond with smaller pixels.
        let pixel = isPreview ? 1 : CGFloat(settings.pixelSize.rawValue)
        let pond = PondView(size: bounds.size, pixel: pixel, inset: 0, colorSpace: window?.screen?.colorSpace)
        pond.scene.fillPond(with: settings.loadDucks(now: .now))
        addSubview(pond)
        self.pond = pond
        minute = -1
        nextFrame()
    }

    /// The home folder of a screen saver is a sandbox, so the path comes from the account.
    private func readSettings() {
        guard let home = getpwuid(getuid())?.pointee.pw_dir.map({ String(cString: $0) }),
            let values = NSDictionary(contentsOfFile: home + "/Library/Preferences/com.benklingeler.pond.plist") as? [String: Any]
        else { return }
        settings = Settings(values: values)
        // The battery saver is for the wallpaper. Here the pond always moves.
        settings.isSaving = false
    }

    @objc private func nextFrame() {
        guard let pond else { return }
        if pond.frame.size != bounds.size { return buildPond() }
        let now = Date.now, current = Calendar.current.component(.minute, from: now)
        if current != minute {
            minute = current
            readSettings()
            pond.scene.apply(settings, now: now)
            pond.show(InfoPanel.make(now: now, settings: settings, meeting: nil, battery: Battery.read(), tones: pond.scene.tones))
        }
        pond.scene.step(1 / Self.framesPerSecond)
        if pond.scene.time > nextSurprise {
            nextSurprise = pond.scene.time + .random(in: 15...40)
            pond.scene.surprise()
        }
        pond.drawPond()
    }
}
