import AppKit

/// Draws the wallpaper into a picture without opening a window, with sample data:
/// `Pond --snapshot out.png [snow|rain|clear] [hungry] [sleeping] [feeding] [petting] [saver] [empty] [laptop] [night]`
struct Snapshot {
    private let path: String
    private let flags: Set<String>

    init?(arguments: [String]) {
        guard let index = arguments.firstIndex(of: "--snapshot"), arguments.count > index + 1 else { return nil }
        path = arguments[index + 1]
        flags = Set(arguments[(index + 2)...])
    }

    func write() {
        let screen = flags.contains("laptop") ? (width: 1470, height: 956) : (width: 2560, height: 1440)
        let pixel = Int(Wallpaper.pixel), inset = 80 / pixel, isEmpty = flags.contains("empty")
        let scene = PondScene(width: screen.width / pixel, height: screen.height / pixel, leftEdge: inset)
        let code = flags.contains("rain") ? 61 : flags.contains("clear") ? 0 : 73
        let weather = Weather(temperature: -3, code: code, isDay: !flags.contains("night"))
        scene.light = SkyLight(isDay: weather.isDay, progress: weather.isDay ? 0.3 : 0.75)
        scene.falling = isEmpty ? .nothing : weather.falling
        scene.fillPond(with: DuckKind.flock.map { _ in flags.contains("hungry") ? DuckCare(fullness: 0.1, affection: 0.1) : DuckCare() })
        for (duck, x) in zip(scene.ducks, [0.36, 0.48, 0.55, 0.66, 0.73]) { duck.x = Double(scene.width) * x }
        // Hungry ducks ask for bread only now and then, so that picture needs more time.
        for _ in 0..<(flags.contains("hungry") ? 100 : 40) { scene.step(1.0 / 8) }
        if flags.contains("sleeping") || flags.contains("saver") { scene.sleepAll() }
        if flags.contains("feeding") {
            scene.feedAll()
            for _ in 0..<14 { scene.step(1.0 / 8) }
        }
        if flags.contains("petting") {
            for duck in scene.ducks { duck.pet(at: scene.time) }
            for _ in 0..<3 { scene.step(1.0 / 8) }
        }
        let now = Date.now
        let panel = InfoPanel.make(
            now: now, settings: Settings(), weather: isEmpty ? .noTown : .known(weather), meeting: isEmpty ? nil : now.addingTimeInterval(flags.contains("rain") ? 700 : 9000),
            battery: isEmpty ? nil : Battery(percent: flags.contains("rain") ? 14 : 78, isDischarging: true), saving: flags.contains("saver"))
        let info = panel.render().canvas
        let origin = Wallpaper.panelOrigin(scene: scene, inset: inset)

        let width = scene.width * pixel, height = scene.height * pixel
        guard let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue), let pond = scene.render().image(), let text = info.image() else { return }
        context.interpolationQuality = .none
        context.draw(pond, in: CGRect(x: 0, y: 0, width: width, height: height))
        context.draw(text, in: CGRect(x: origin.x * pixel, y: height - (origin.y + info.height) * pixel, width: info.width * pixel, height: info.height * pixel))
        guard let image = context.makeImage() else { return }
        try? NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
    }
}
