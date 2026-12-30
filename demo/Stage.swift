import AppKit

/// A pond with a clock of its own, so that a picture can show any hour and any weather. It draws with the code of the app.
final class Stage {
    static let town = Town(name: "Berlin", country: "Germany", latitude: 52.52, longitude: 13.41)
    /// Day and night are equally long on this date.
    static let midnight = Calendar.current.date(from: DateComponents(year: 2026, month: 9, day: 22))!

    let scene: PondScene
    let cares: [DuckCare]
    private let settings = Settings(values: [:])
    /// Taken once like in the app, or the clock would ride on the waves.
    private let panelOrigin: (x: Int, y: Int)
    private(set) var now = Stage.midnight

    init(width: Int, height: Int, ducks: Int = 5, care: DuckCare = DuckCare(), hasBall: Bool = true) {
        settings.hasBall = hasBall
        scene = PondScene(width: width, height: height, leftEdge: 8)
        panelOrigin = InfoPanel.origin(scene: scene, inset: 0)
        cares = (0..<ducks).map { _ in DuckCare(fullness: care.fullness, affection: care.affection) }
        scene.fillPond(with: cares)
        for (duck, x) in zip(scene.ducks, [0.36, 0.47, 0.55, 0.66, 0.73]) { duck.x = Double(width) * x }
        settings.town = Self.town
    }

    /// `code` is a weather code of Open-Meteo: 1 clear, 2 some clouds, 3 cloudy, 61 rain, 73 snow.
    func set(hour: Double, code: Int, temperature: Double) {
        now = Self.midnight.addingTimeInterval(hour * 3600)
        settings.weather = Weather(temperature: temperature, code: code, isDay: SkyLight(at: now, town: Self.town).isDay, loaded: now)
        scene.apply(settings, now: now)
    }

    func run(seconds: Double) { for _ in 0..<Int(seconds * PondScene.framesPerSecond) { scene.step(1 / PondScene.framesPerSecond) } }

    func draw(scale: Int, showsPanel: Bool = true) -> CGImage {
        let context = bitmap(scene.width * scale, scene.height * scale)
        place(scene.render(), on: context, x: 0, y: 0, scale: scale)
        if showsPanel {
            let battery = Battery(percent: 78, isDischarging: true)
            let panel = InfoPanel.make(now: now, settings: settings, meeting: nil, battery: battery, tones: scene.tones).render().canvas
            place(panel, on: context, x: panelOrigin.x * scale, y: panelOrigin.y * scale, scale: scale)
        }
        return context.makeImage()!
    }
}

func bitmap(_ width: Int, _ height: Int) -> CGContext {
    let context = CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
    context.interpolationQuality = .none
    return context
}

/// `x` and `y` are the upper left corner, measured from the upper left of the picture.
func place(_ canvas: Canvas, on context: CGContext, x: Int, y: Int, scale: Int) {
    let width = canvas.width * scale, height = canvas.height * scale
    context.draw(canvas.image()!, in: CGRect(x: x, y: context.height - y - height, width: width, height: height))
}

func save(_ image: CGImage, _ path: String) {
    let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])!
    try! png.write(to: URL(fileURLWithPath: path))
    print("\(path) \(image.width)x\(image.height), \(png.count / 1024) KB")
}
