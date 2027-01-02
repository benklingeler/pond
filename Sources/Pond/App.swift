import AppKit
import IOKit.ps

final class App: NSObject, NSApplicationDelegate {
    /// How long the pond moves after a click while the battery saver is on.
    private static let saverWakeSeconds = 20.0

    private(set) var settings = Settings(values: [:])
    let meetings = Meetings()
    private(set) var isPaused = false

    private var battery: Battery?
    private var isOnBattery = false
    private var wallpapers: [Wallpaper] = []
    private var cares: [DuckCare] = []
    private var caresAged = Date.now
    private var frameTimer: Timer?
    private var minuteTimer: Timer?
    private var awakeUntil = Date.distantPast
    private var weatherChecked = Date.distantPast
    private var statusMenu: StatusMenu?
    private var settingsWindow: SettingsWindow?
    private var clickMonitor: Any?
    /// Where the mouse button went down, if that was on the open desktop.
    private var pressed: NSPoint?
    private var lastPointer: NSPoint?
    /// Whether the pointer is on the open desktop.
    private var isPointerFree = false
    private var isClearingMenuBar = false
    /// Whether the system wallpaper is the light one now.
    private var isLight = false
    /// Whether the system wallpaper shows ice now.
    private var isFrozen = false

    // MARK: Start

    func applicationDidFinishLaunching(_ notification: Notification) {
        // The ducks are saved at every start, so without them this is the first one.
        if UserDefaults.standard.data(forKey: "ducks") == nil {
            for (key, value) in Settings.firstValues(for: .current) { UserDefaults.standard.set(value, forKey: key) }
        }
        settings = Settings(values: UserDefaults.standard.dictionaryRepresentation()) { [weak self] key, value in
            UserDefaults.standard.set(value, forKey: key)
            self?.settingChanged(key)
        }
        cares = settings.loadDucks(now: .now)
        isOnBattery = readPower()
        if settings.savesOnBattery { settings.isSaving = isOnBattery }
        NSApp.mainMenu = SettingsWindow.shortcuts()
        statusMenu = StatusMenu(app: self)
        buildWallpapers()

        let center = NotificationCenter.default, workspace = NSWorkspace.shared.notificationCenter
        center.addObserver(self, selector: #selector(screensChanged), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        center.addObserver(self, selector: #selector(visibilityChanged), name: NSWindow.didChangeOcclusionStateNotification, object: nil)
        center.addObserver(self, selector: #selector(powerChanged), name: .NSProcessInfoPowerStateDidChange, object: nil)
        workspace.addObserver(self, selector: #selector(wokeUp), name: NSWorkspace.didWakeNotification, object: nil)
        workspace.addObserver(self, selector: #selector(spaceChanged), name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
        watchBattery()
        clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .leftMouseUp]) { [weak self] event in
            if event.type == .leftMouseDown { self?.mousePressed() } else { self?.mouseReleased() }
        }

        meetings.onChange = { [weak self] in
            self?.updatePanels()
            self?.settingsWindow?.readMac()
        }
        if settings.shows(.meeting), meetings.access == .notDetermined { meetings.requestAccess() }
        minutePassed()
        updateMotion()
    }

    func applicationWillTerminate(_ notification: Notification) {
        saveDucks()
        SystemWallpaper.restore()
    }

    private func watchBattery() {
        let context = Unmanaged.passUnretained(self).toOpaque()
        let callback: IOPowerSourceCallbackType = { context in
            guard let context else { return }
            let app = Unmanaged<App>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated { app.powerChanged() }
        }
        if let source = IOPSNotificationCreateRunLoopSource(callback, context)?.takeRetainedValue() {
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .defaultMode)
        }
    }

    /// The first screen is the one with the menu bar.
    private var pondScreens: [NSScreen] { settings.displays == .all ? NSScreen.screens : Array(NSScreen.screens.prefix(1)) }

    private func coverSystemWallpaper() {
        let screens = pondScreens
        SystemWallpaper.cover(
            screens,
            look: .init(isLight: isLight, isFrozen: isFrozen, tint: settings.tint, pixelSize: settings.pixelSize, duckCount: settings.duckCount))
        SystemWallpaper.uncover(NSScreen.screens.filter { !screens.contains($0) })
    }

    private func buildWallpapers() {
        isLight = settings.light(now: .now).isLight
        wallpapers.forEach { $0.close() }
        wallpapers = pondScreens.map { Wallpaper(screen: $0, pixel: CGFloat(settings.pixelSize.rawValue)) }
        wallpapers.forEach { $0.scene.fillPond(with: cares) }
        if settings.isSaving { wallpapers.forEach { $0.scene.sleepAll() } }
        refresh()
        coverSystemWallpaper()
        wallpapers.forEach { $0.drawPond() }
        clearMenuBar()
    }

    /// macOS keeps the wrong fade behind the menu bar if the wallpaper turned light or dark while Pond covered it. So
    /// Pond steps aside until macOS has seen the new one, which usually takes a few tenths of a second.
    private func clearMenuBar() {
        guard !isClearingMenuBar else { return }
        isClearingMenuBar = true
        wallpapers.forEach { $0.stepAside() }
        Task {
            for wait in 0..<10 {
                try? await Task.sleep(for: .milliseconds(300))
                if wait > 0, statusMenu?.isMenuBarDark == !isLight { break }
            }
            wallpapers.forEach { $0.appear() }
            isClearingMenuBar = false
            updateMotion()
        }
    }

    // MARK: Motion

    private var isMoving: Bool { !isPaused && (!settings.isSaving || awakeUntil > .now) && wallpapers.contains(where: \.isVisible) }

    private func updateMotion() {
        if isMoving, frameTimer == nil {
            let timer = Timer(timeInterval: 1 / PondScene.framesPerSecond, target: self, selector: #selector(nextFrame), userInfo: nil, repeats: true)
            timer.tolerance = 0.003
            RunLoop.main.add(timer, forMode: .common)
            frameTimer = timer
        } else if !isMoving, let timer = frameTimer {
            timer.invalidate()
            frameTimer = nil
            if settings.isSaving {
                wallpapers.forEach {
                    $0.scene.sleepAll(); $0.drawPond()
                }
            }
        }
    }

    @objc private func nextFrame() {
        let pointer = NSEvent.mouseLocation
        // Looking for windows above the desktop is the expensive part, so a resting pointer is not checked again.
        if pointer != lastPointer {
            lastPointer = pointer
            isPointerFree = isDesktop(pointer)
        }
        for wallpaper in wallpapers where wallpaper.isVisible {
            wallpaper.scene.pointer = wallpaper.pondPoint(pointer)
            wallpaper.hover(isPointerFree && pressed == nil ? pointer : nil)
            wallpaper.scene.step(1 / PondScene.framesPerSecond)
            wallpaper.drawPond()
        }
        if settings.isSaving, awakeUntil <= .now { updateMotion() }
    }

    // MARK: Clicks

    private func mousePressed() {
        let point = NSEvent.mouseLocation
        pressed = isDesktop(point) ? point : nil
    }

    /// Only a click counts. Whoever moves the mouse in between draws a selection box or drags a file.
    private func mouseReleased() {
        let point = NSEvent.mouseLocation
        defer { pressed = nil }
        guard let pressed, hypot(point.x - pressed.x, point.y - pressed.y) < 4 else { return }
        for wallpaper in wallpapers {
            switch wallpaper.spot(at: point) {
            case .panel(.setTown): showSettings()
            case .panel(.toggleSaver): settings.isSaving.toggle()
            case .panel(nil), nil: break
            case .pond(let x, let y):
                guard !isPaused else { return }
                wakePond()
                wallpaper.scene.click(x: x, y: y)
                saveDucks()
            }
        }
    }

    /// True if no window, menu bar or Dock covers the point.
    private func isDesktop(_ point: NSPoint) -> Bool {
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(point) }), screen.visibleFrame.contains(point),
            let main = NSScreen.screens.first,
            let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
        else { return false }
        let flipped = CGPoint(x: point.x, y: main.frame.maxY - point.y)
        return !windows.contains { window in
            guard let layer = window[kCGWindowLayer as String] as? Int, (0..<Int(CGWindowLevelForKey(.dockWindow))).contains(layer),
                (window[kCGWindowAlpha as String] as? Double ?? 1) > 0,
                let bounds = window[kCGWindowBounds as String] as? NSDictionary, let frame = CGRect(dictionaryRepresentation: bounds)
            else { return false }
            return frame.contains(flipped)
        }
    }

    private func wakePond() {
        guard settings.isSaving else { return }
        awakeUntil = Date.now.addingTimeInterval(Self.saverWakeSeconds)
        updateMotion()
    }

    // MARK: Every minute

    @objc private func minutePassed() {
        let now = Date.now
        let next = Calendar.current.nextDate(after: now, matching: DateComponents(second: 0), matchingPolicy: .nextTime) ?? now.addingTimeInterval(60)
        minuteTimer?.invalidate()
        let timer = Timer(fireAt: next, interval: 0, target: self, selector: #selector(minutePassed), userInfo: nil, repeats: false)
        timer.tolerance = 0.5
        RunLoop.main.add(timer, forMode: .common)
        minuteTimer = timer

        // Measured instead of assumed, because no minute passes here while the Mac sleeps.
        cares.forEach { $0.pass(max(0, now.timeIntervalSince(caresAged))) }
        caresAged = now
        battery = Battery.read()
        refresh()
        updateMotion()
        saveDucks()
        Task { await refreshWeather() }
    }

    /// Brings the ponds and the info line in line with the settings, the weather and the time.
    private func refresh() {
        for wallpaper in wallpapers {
            wallpaper.scene.apply(settings, now: .now)
            if frameTimer == nil { wallpaper.drawPond() }
        }
        updatePanels()
        let wasLight = isLight, wasFrozen = isFrozen
        isLight = settings.light(now: .now).isLight
        isFrozen = wallpapers.first?.scene.isFrozen ?? false
        if isLight != wasLight || isFrozen != wasFrozen { coverSystemWallpaper() }
        if isLight != wasLight { clearMenuBar() }
    }

    private func updatePanels() {
        let meeting = settings.shows(.meeting) ? meetings.next(after: .now) : nil
        for wallpaper in wallpapers {
            wallpaper.show(InfoPanel.make(now: .now, settings: settings, meeting: meeting, battery: battery, tones: wallpaper.scene.tones))
        }
    }

    private func saveDucks() { settings.save(ducks: cares, now: .now) }

    // MARK: Weather

    /// Asks every 30 minutes, or every 5 minutes after a failure.
    private func refreshWeather() async {
        guard settings.needsWeather, let town = settings.town else { return }
        let isFresh = settings.weather.map { Date.now.timeIntervalSince($0.loaded) < 1800 } ?? false
        guard !isFresh, Date.now.timeIntervalSince(weatherChecked) >= 290 else { return }
        weatherChecked = .now
        if let current = try? await OpenMeteo.current(in: town), town == settings.town { settings.weather = current }
    }

    /// Returns what went wrong, or nil.
    func setTown(_ name: String) async -> String? {
        do {
            guard let town = try await OpenMeteo.find(name) else { return Self.unknownTown(name) }
            settings.weather = nil
            settings.town = town
            weatherChecked = .distantPast
            await refreshWeather()
            return nil
        } catch {
            return Self.noAnswer
        }
    }

    static func unknownTown(_ name: String) -> String { "No town called \(name). Check the spelling or try the next larger town." }
    static let noAnswer = "The weather service did not answer. Check your connection and try again."

    // MARK: Settings and menu commands

    private func settingChanged(_ key: String) {
        switch key {
        case "ducks", "ducksSaved": return
        case "savesOnBattery":
            if settings.savesOnBattery, settings.isSaving != isOnBattery { settings.isSaving = isOnBattery }
            return
        case "pixel", "displays": return buildWallpapers()
        case "duckCount":
            cares = settings.ducks(from: cares)
            saveDucks()
            for wallpaper in wallpapers {
                wallpaper.scene.fillPond(with: cares)
                if settings.isSaving { wallpaper.scene.sleepAll() }
            }
        case "saving":
            awakeUntil = .distantPast
            if !settings.isSaving { wallpapers.forEach { $0.scene.wakeAll() } }
            updateMotion()
        case "hidden":
            if settings.shows(.meeting), meetings.access == .notDetermined { meetings.requestAccess() }
        default: break
        }
        refresh()
        if ["tint", "duckCount"].contains(key) { coverSystemWallpaper() }
        if ["hidden", "skyWeather"].contains(key) { Task { await refreshWeather() } }
    }

    func feedDucks() {
        wakePond()
        wallpapers.forEach { $0.scene.feedAll() }
    }

    func kickBall() {
        if !settings.hasBall { settings.hasBall = true }
        wakePond()
        wallpapers.forEach { $0.scene.kickBall() }
    }

    func togglePause() {
        isPaused.toggle()
        updateMotion()
    }

    func showSettings() {
        if settingsWindow == nil { settingsWindow = SettingsWindow(app: self) { [weak self] in self?.settingsWindow = nil } }
        settingsWindow?.show()
    }

    // MARK: System events

    @objc private func screensChanged() {
        buildWallpapers()
        updateMotion()
        settingsWindow?.readMac()
    }

    @objc private func spaceChanged() {
        coverSystemWallpaper()
        Task {
            try? await Task.sleep(for: .seconds(1))
            if statusMenu?.isMenuBarDark == isLight { clearMenuBar() }
        }
    }

    @objc private func visibilityChanged() { updateMotion() }

    /// Reads the battery and returns whether the Mac should save energy now.
    private func readPower() -> Bool {
        battery = Battery.read()
        return battery?.isDischarging == true || ProcessInfo.processInfo.isLowPowerModeEnabled
    }

    @objc nonisolated private func powerChanged() {
        Task { @MainActor in
            let before = isOnBattery
            isOnBattery = readPower()
            // Only a change counts, so that a click on the battery holds until the charger is plugged in or out.
            if settings.savesOnBattery, isOnBattery != before, settings.isSaving != isOnBattery { settings.isSaving = isOnBattery }
            updatePanels()
        }
    }

    @objc private func wokeUp() {
        weatherChecked = .distantPast
        minutePassed()
    }
}
