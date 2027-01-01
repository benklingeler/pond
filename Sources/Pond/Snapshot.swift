import AppKit
import SwiftUI

/// Draws the wallpaper into a picture without opening a window, with sample data:
/// `Pond --snapshot out.png [snow|rain|clear|cloudy] [frozen] [dawn|night] [gray|strong] [hungry] [sleeping] [feeding] [petting] [playing]
/// [snowman|headless] [saver] [empty] [laptop]`, where `snow` freezes the pond too and a snowman needs one of the two, or `Pond --snapshot out.png settings [dark|light] [more] [empty] [searching|unknown|offline] [blocked]` for
/// the settings window, where `unknown` and `offline` are a failed search and `blocked` is without the calendar and the login item, or
/// `Pond --snapshot out.png lockscreen [frozen] [night] [laptop]` for the still picture that becomes the system wallpaper.
struct Snapshot {
    private let path: String
    private let flags: Set<String>

    init?(arguments: [String]) {
        guard let index = arguments.firstIndex(of: "--snapshot"), arguments.count > index + 1 else { return nil }
        path = arguments[index + 1]
        flags = Set(arguments[(index + 2)...])
    }

    func write() {
        if flags.contains("settings") { return writeSettings() }
        let screen = flags.contains("laptop") ? (width: 1470, height: 956) : (width: 2560, height: 1440)
        if flags.contains("lockscreen") {
            let look = SystemWallpaper.Look(isLight: !flags.contains("night"), isFrozen: flags.contains("frozen"))
            if let still = SystemWallpaper.still(look, width: screen.width, height: screen.height, scale: 1) { save(NSBitmapImageRep(cgImage: still)) }
            return
        }
        let settings = sampleSettings(), now = Date.now, isEmpty = flags.contains("empty")
        let pixel = settings.pixelSize.rawValue, inset = 80 / pixel
        let scene = PondScene(width: screen.width / pixel, height: screen.height / pixel, leftEdge: inset)
        scene.fillPond(with: DuckKind.flock.map { _ in flags.contains("hungry") ? DuckCare(fullness: 0.1, affection: 0.1) : DuckCare() })
        for (duck, x) in zip(scene.ducks, [0.36, 0.48, 0.55, 0.66, 0.73]) { duck.x = Double(scene.width) * x }
        scene.apply(settings, now: now)
        if flags.contains("dawn") { scene.light = SkyLight(isDay: true, progress: 0.06, distance: 900) }
        act(on: scene)

        let panel = InfoPanel.make(
            now: now, settings: settings, meeting: isEmpty ? nil : now.addingTimeInterval(flags.contains("rain") ? 700 : 9000),
            battery: isEmpty ? nil : Battery(percent: flags.contains("rain") ? 14 : 78, isDischarging: true), tones: scene.tones)
        let info = panel.render().canvas
        let origin = InfoPanel.origin(scene: scene, inset: inset)

        let width = scene.width * pixel, height = scene.height * pixel
        guard
            let context = CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue), let pond = scene.render().image(), let text = info.image()
        else { return }
        context.interpolationQuality = .none
        context.draw(pond, in: CGRect(x: 0, y: 0, width: width, height: height))
        context.draw(text, in: CGRect(x: origin.x * pixel, y: height - (origin.y + info.height) * pixel, width: info.width * pixel, height: info.height * pixel))
        if let image = context.makeImage() { save(NSBitmapImageRep(cgImage: image)) }
    }

    private func sampleSettings() -> Settings {
        let settings = Settings(values: [:]), isDay = !flags.contains("night")
        let code = flags.contains("rain") ? 61 : flags.contains("snow") ? 73 : flags.contains("cloudy") ? 3 : 1
        settings.skyMode = isDay ? .day : .night
        settings.tint = flags.contains("gray") ? .gray : flags.contains("strong") ? .strong : .slight
        settings.isSaving = flags.contains("saver")
        guard !flags.contains("empty") else { return settings }
        settings.town = Town(name: "Berlin", country: "Germany", latitude: 52.52, longitude: 13.41)
        settings.weather = Weather(temperature: flags.contains("snow") || flags.contains("frozen") ? -4 : 3, code: code, isDay: isDay)
        return settings
    }

    private func act(on scene: PondScene) {
        func run(_ steps: Int) { for _ in 0..<steps { scene.step(1 / PondScene.framesPerSecond) } }
        // Hungry ducks ask for bread only now and then, so that picture needs more time.
        run(flags.contains("hungry") ? 100 : 40)
        if flags.contains("sleeping") || flags.contains("saver") { scene.sleepAll() }
        if flags.contains("feeding") {
            scene.feedAll()
            run(14)
        }
        if flags.contains("petting") {
            for duck in scene.ducks { duck.pet(at: scene.time) }
            run(3)
        }
        if flags.contains("playing") {
            // One click each on the open sky, the reeds, a pad next to the frog and the deep water.
            let width = Double(scene.width), height = Double(scene.height)
            scene.click(x: width * 0.5, y: 12)
            scene.click(x: width * 0.86, y: scene.waterline(width * 0.86) - 10)
            scene.click(x: width * 0.75 + 28, y: scene.waterline(width * 0.75 + 28) - 1)
            scene.click(x: width * 0.3, y: height * 0.95)
            scene.kickBall()
            run(4)
        }
        if flags.contains("snowman") || flags.contains("headless") {
            // Three clicks left of the ball, then one on the ball, which flies to the head.
            let x = Double(scene.width) * 0.6 - 45, level = scene.waterline(x)
            for height in [2.0, 8, 19] { scene.click(x: x, y: level - height) }
            run(70)
            if flags.contains("headless") {
                scene.kickBall(fromX: Double(scene.width))
                run(10)
            }
        }
    }

    private func writeSettings() {
        let settings = sampleSettings(), state = SettingsState(app: App())
        state.showsMore = flags.contains("more")
        state.formRoom = .infinity
        state.displayCount = 2
        state.isSearching = flags.contains("searching")
        state.townProblem = flags.contains("unknown") ? App.unknownTown("Berlni") : flags.contains("offline") ? App.noAnswer : nil
        state.isChangingTown = state.isSearching || state.townProblem != nil
        state.town = flags.contains("unknown") ? "Berlni" : state.isChangingTown ? "Berlin" : ""
        if flags.contains("blocked") {
            state.calendarAccess = .denied
            state.login = .requiresApproval
            settings.hidden = [.battery]
        } else {
            state.calendarAccess = .fullAccess
        }
        let view = NSHostingView(rootView: SettingsView(settings: settings, state: state))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 460, height: 700), styleMask: .borderless, backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: flags.contains("light") ? .aqua : .darkAqua)
        window.contentView = view
        RunLoop.main.run(until: .now + 0.3)
        window.setContentSize(view.fittingSize)
        RunLoop.main.run(until: .now + 0.3)
        // Twice as large, to be sharp on every screen.
        let size = view.bounds.size
        guard
            let picture = NSBitmapImageRep(
                bitmapDataPlanes: nil, pixelsWide: Int(size.width) * 2, pixelsHigh: Int(size.height) * 2, bitsPerSample: 8, samplesPerPixel: 4,
                hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
        else { return }
        picture.size = size
        view.cacheDisplay(in: view.bounds, to: picture)
        save(picture)
    }

    private func save(_ picture: NSBitmapImageRep) {
        try? picture.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
    }
}
