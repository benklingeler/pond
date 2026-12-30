import AppKit
import IOKit.ps
import ServiceManagement

final class App: NSObject, NSApplicationDelegate {
    private static let framesPerSecond = 8.0
    /// How long the ducks stay awake after a click while the battery saver is on.
    private static let saverWakeSeconds = 20.0

    let settings = Settings()
    let meetings = Meetings()
    private(set) var weather = WeatherState.noTown
    private(set) var battery = Battery.read()
    private(set) var isPaused = false

    private var wallpapers: [Wallpaper] = []
    private var cares: [DuckCare] = []
    private var caresAged = Date.now
    private var frameTimer: Timer?
    private var minuteTimer: Timer?
    private var awakeUntil = Date.distantPast
    private var weatherChecked = Date.distantPast
    private var weatherLoaded = Date.distantPast
    private var statusMenu: StatusMenu?
    private var clickMonitor: Any?
    private var isClearingMenuBar = false

    var isSaving: Bool {
        switch settings.saver {
        case .on: true
        case .off: false
        case .automatic: battery?.isDischarging == true || ProcessInfo.processInfo.isLowPowerModeEnabled
        }
    }

    var duckCount: Int { cares.count }

    // MARK: Start

    func applicationDidFinishLaunching(_ notification: Notification) {
        cares = settings.loadDucks(now: .now)
        weather = settings.town == nil ? .noTown : .unknown
        statusMenu = StatusMenu(app: self)
        buildWallpapers()

        let center = NotificationCenter.default, workspace = NSWorkspace.shared.notificationCenter
        center.addObserver(self, selector: #selector(screensChanged), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        center.addObserver(self, selector: #selector(visibilityChanged), name: NSWindow.didChangeOcclusionStateNotification, object: nil)
        center.addObserver(self, selector: #selector(powerChanged), name: .NSProcessInfoPowerStateDidChange, object: nil)
        workspace.addObserver(self, selector: #selector(wokeUp), name: NSWorkspace.didWakeNotification, object: nil)
        workspace.addObserver(self, selector: #selector(spaceChanged), name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
        watchBattery()
        clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown) { [weak self] _ in self?.clicked() }

        meetings.onChange = { [weak self] in self?.updatePanels() }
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

    private func buildWallpapers() {
        SystemWallpaper.cover()
        wallpapers.forEach { $0.close() }
        wallpapers = NSScreen.screens.map(Wallpaper.init)
        wallpapers.forEach { $0.scene.fillPond(with: cares) }
        if isSaving { wallpapers.forEach { $0.scene.sleepAll() } }
        applyWeather()
        moveSkyLight()
        updatePanels()
        wallpapers.forEach { $0.drawPond() }
        clearMenuBar()
    }

    /// macOS keeps a light fade behind the menu bar if the wallpaper turned dark while Pond covered it. So Pond steps
    /// aside until macOS has seen the dark one, which usually takes a few tenths of a second.
    private func clearMenuBar() {
        guard !isClearingMenuBar else { return }
        isClearingMenuBar = true
        wallpapers.forEach { $0.stepAside() }
        Task {
            for wait in 0..<10 {
                try? await Task.sleep(for: .milliseconds(300))
                if wait > 0, statusMenu?.isMenuBarDark == true { break }
            }
            wallpapers.forEach { $0.appear() }
            isClearingMenuBar = false
            updateMotion()
        }
    }

    // MARK: Motion

    private var isMoving: Bool { !isPaused && (!isSaving || awakeUntil > .now) && wallpapers.contains(where: \.isVisible) }

    private func updateMotion() {
        if isMoving, frameTimer == nil {
            let timer = Timer(timeInterval: 1 / Self.framesPerSecond, target: self, selector: #selector(nextFrame), userInfo: nil, repeats: true)
            timer.tolerance = 0.03
            RunLoop.main.add(timer, forMode: .common)
            frameTimer = timer
        } else if !isMoving, let timer = frameTimer {
            timer.invalidate()
            frameTimer = nil
            if isSaving { wallpapers.forEach { $0.scene.sleepAll(); $0.drawPond() } }
        }
    }

    @objc private func nextFrame() {
        let pointer = NSEvent.mouseLocation
        for wallpaper in wallpapers where wallpaper.isVisible {
            wallpaper.scene.pointer = wallpaper.pondPoint(pointer)
            wallpaper.scene.step(1 / Self.framesPerSecond)
            wallpaper.drawPond()
        }
        if isSaving, awakeUntil <= .now { updateMotion() }
    }

    // MARK: Clicks

    private func clicked() {
        let point = NSEvent.mouseLocation
        guard !isPaused, let wallpaper = wallpapers.first(where: { $0.pondPoint(point) != nil }), isDesktop(point) else { return }
        if let action = wallpaper.panelAction(at: point) {
            switch action {
            case .setTown: askForTown()
            case .nextSaver: setSaver(settings.saver.next)
            }
        } else if let spot = wallpaper.pondPoint(point) {
            wakeDucks()
            wallpaper.scene.click(x: spot.x, y: spot.y)
            saveDucks()
        }
    }

    /// True if no window, menu bar or Dock covers the point.
    private func isDesktop(_ point: NSPoint) -> Bool {
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(point) }), screen.visibleFrame.contains(point),
              let main = NSScreen.screens.first,
              let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else { return false }
        let flipped = CGPoint(x: point.x, y: main.frame.maxY - point.y)
        return !windows.contains { window in
            guard let layer = window[kCGWindowLayer as String] as? Int, (0..<Int(CGWindowLevelForKey(.dockWindow))).contains(layer),
                  (window[kCGWindowAlpha as String] as? Double ?? 1) > 0,
                  let bounds = window[kCGWindowBounds as String] as? NSDictionary, let frame = CGRect(dictionaryRepresentation: bounds) else { return false }
            return frame.contains(flipped)
        }
    }

    private func wakeDucks() {
        guard isSaving else { return }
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
        let hour = Calendar.current.component(.hour, from: now)
        wallpapers.forEach { $0.scene.isNight = hour >= 23 || hour < 7 }
        moveSkyLight()
        battery = Battery.read()
        updatePanels()
        updateMotion()
        saveDucks()
        Task { await refreshWeather() }
    }

    private func moveSkyLight() {
        let light = SkyLight(at: .now, town: settings.town)
        for wallpaper in wallpapers {
            wallpaper.scene.light = light
            if frameTimer == nil { wallpaper.drawPond() }
        }
    }

    private func updatePanels() {
        let meeting = settings.shows(.meeting) ? meetings.next(after: .now) : nil
        let panel = InfoPanel.make(now: .now, settings: settings, weather: weather, meeting: meeting, battery: battery, saving: isSaving)
        wallpapers.forEach { $0.show(panel) }
    }

    private func saveDucks() { settings.save(ducks: cares, now: .now) }

    // MARK: Weather

    /// Asks every 30 minutes, or every 5 minutes after a failure. Weather older than three hours is not shown.
    private func refreshWeather(force: Bool = false) async {
        guard settings.shows(.weather), let town = settings.town else { return }
        let isFresh = Date.now.timeIntervalSince(weatherLoaded) < 1800
        guard force || (!isFresh && Date.now.timeIntervalSince(weatherChecked) >= 290) else { return }
        weatherChecked = .now
        if let current = try? await OpenMeteo.current(in: town) {
            weather = .known(current)
            weatherLoaded = .now
        } else if Date.now.timeIntervalSince(weatherLoaded) > 3 * 3600 {
            weather = .unknown
        }
        applyWeather()
        updatePanels()
    }

    private func applyWeather() {
        for wallpaper in wallpapers {
            wallpaper.scene.falling = settings.shows(.weather) ? weather.falling : .nothing
            if frameTimer == nil { wallpaper.drawPond() }
        }
    }

    func askForTown() {
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
        field.placeholderString = "Berlin"
        field.stringValue = settings.town?.name ?? ""
        let alert = NSAlert()
        alert.messageText = "Which town is your weather from?"
        alert.informativeText = "The name goes to Open-Meteo.com, the free weather service."
        alert.accessoryView = field
        alert.addButton(withTitle: "Set town")
        alert.addButton(withTitle: "Cancel")
        alert.window.initialFirstResponder = field
        NSApp.activate()
        let name = alert.runModal() == .alertFirstButtonReturn ? field.stringValue.trimmingCharacters(in: .whitespaces) : ""
        if !name.isEmpty { Task { await setTown(name) } }
    }

    private func setTown(_ name: String) async {
        do {
            guard let town = try await OpenMeteo.find(name) else { return tell("No town called \(name)", "Check the spelling or try the next larger town.") }
            settings.town = town
            moveSkyLight()
            weather = .unknown
            weatherLoaded = .distantPast
            await refreshWeather(force: true)
        } catch {
            tell("The weather service did not answer", "Check your connection and set the town again.")
        }
    }

    private func tell(_ title: String, _ text: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = text
        NSApp.activate()
        alert.runModal()
    }

    // MARK: Menu commands

    func setDuckCount(_ count: Int) {
        cares = cares.prefix(count) + (0..<max(0, count - cares.count)).map { _ in DuckCare() }
        saveDucks()
        for wallpaper in wallpapers {
            wallpaper.scene.fillPond(with: cares)
            if isSaving { wallpaper.scene.sleepAll() }
            wallpaper.drawPond()
        }
    }

    func feedDucks() {
        wakeDucks()
        wallpapers.forEach { $0.scene.feedAll() }
    }

    func setSaver(_ saver: Settings.Saver) {
        settings.saver = saver
        awakeUntil = .distantPast
        powerChanged()
    }

    func toggle(_ info: Settings.Info) {
        settings.toggle(info)
        if info == .meeting, settings.shows(.meeting), meetings.access == .notDetermined { meetings.requestAccess() }
        applyWeather()
        updatePanels()
        Task { await refreshWeather() }
    }

    func togglePause() {
        isPaused.toggle()
        updateMotion()
    }

    func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() } else { try SMAppService.mainApp.register() }
        } catch {
            tell("Start at login could not be changed", error.localizedDescription)
        }
    }

    // MARK: System events

    @objc private func screensChanged() {
        buildWallpapers()
        updateMotion()
    }

    @objc private func spaceChanged() {
        SystemWallpaper.cover()
        Task {
            try? await Task.sleep(for: .seconds(1))
            if statusMenu?.isMenuBarDark == false { clearMenuBar() }
        }
    }

    @objc private func visibilityChanged() { updateMotion() }

    @objc nonisolated private func powerChanged() {
        Task { @MainActor in
            battery = Battery.read()
            updatePanels()
            updateMotion()
        }
    }

    @objc private func wokeUp() {
        weatherChecked = .distantPast
        minutePassed()
        updateMotion()
    }
}
