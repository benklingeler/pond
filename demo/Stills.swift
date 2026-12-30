import AppKit

/// Sheets that show the pond through a day, in different weather, and the ducks from hungry to asleep.
enum Stills {
    static func write(to folder: String) {
        let hours: [(Double, Int, Double)] = [(7.1, 1, 9), (10, 2, 14), (14, 1, 19), (18.9, 1, 16), (20, 1, 13), (24.5, 0, 9)]
        save(sheet(hours.map { pond(hour: $0, code: $1, temperature: $2) }, columns: 2, gap: 16), "\(folder)/day.png")
        let weather: [(Double, Int, Double)] = [(11, 61, 12), (11, 73, -2)]
        save(sheet(weather.map { pond(hour: $0, code: $1, temperature: $2) }, columns: 2, gap: 16), "\(folder)/weather.png")
        save(sheet([hungry(), fed(), petted(), playing(), asleep()], columns: 5, gap: 16), "\(folder)/ducks.png")
    }

    private static func pond(hour: Double, code: Int, temperature: Double) -> CGImage {
        let stage = Stage(width: 490, height: 318)
        stage.set(hour: hour, code: code, temperature: temperature)
        stage.run(seconds: 5)
        if hour > 23 { stage.scene.sleepAll() }
        return stage.draw(scale: 2)
    }

    // MARK: Ducks

    private static func hungry() -> CGImage {
        let stage = closeUp(care: DuckCare(fullness: 0.1, affection: 0.6))
        // Each duck asks for bread only now and then, so this looks for a moment when most of them do.
        var best = (count: -1, image: portrait(stage, "HUNGRY"))
        for _ in 0..<60 {
            stage.run(seconds: 0.25)
            lineUp(stage.scene.ducks)
            let image = portrait(stage, "HUNGRY"), count = pixels(of: rgb(0x8A6A3E), in: image)
            if count > best.count { best = (count, image) }
        }
        return best.image
    }

    private static func fed() -> CGImage {
        let stage = closeUp()
        stage.scene.feedAll()
        stage.run(seconds: 1.5)
        return portrait(stage, "FED")
    }

    private static func petted() -> CGImage {
        let stage = closeUp()
        for duck in stage.scene.ducks { duck.pet(at: stage.scene.time) }
        stage.run(seconds: 0.4)
        return portrait(stage, "PETTED")
    }

    private static func playing() -> CGImage {
        let stage = closeUp(hasBall: true)
        stage.scene.kickBall(fromX: 0)
        stage.run(seconds: 0.5)
        return portrait(stage, "AT PLAY")
    }

    private static func asleep() -> CGImage {
        let stage = closeUp(hour: 24.5)
        stage.scene.sleepAll()
        stage.run(seconds: 1)
        return portrait(stage, "ASLEEP")
    }

    private static func closeUp(hour: Double = 13, care: DuckCare = DuckCare(), hasBall: Bool = false) -> Stage {
        let stage = Stage(width: 490, height: 318, ducks: 3, care: care, hasBall: hasBall)
        lineUp(stage.scene.ducks)
        stage.set(hour: hour, code: 0, temperature: 12)
        stage.run(seconds: 0.25)
        return stage
    }

    /// Back into the picture, because ducks swim away.
    private static func lineUp(_ ducks: [Duck]) {
        for (duck, x) in zip(ducks, [272.0, 296, 316]) { duck.x = x }
    }

    /// The part of the pond around the ducks, with a word above it.
    private static func portrait(_ stage: Stage, _ word: String) -> CGImage {
        let scale = 4, area = CGRect(x: 254, y: 222, width: 80, height: 66)
        let picture = stage.draw(scale: scale, showsPanel: false).cropping(to: area.applying(CGAffineTransform(scaleX: CGFloat(scale), y: CGFloat(scale))))!
        let context = bitmap(picture.width, picture.height)
        context.draw(picture, in: CGRect(x: 0, y: 0, width: picture.width, height: picture.height))
        var label = Canvas(width: 72, height: 5)
        label.text(word, x: 0, y: 0, color: stage.scene.tones.text)
        place(label, on: context, x: 5 * scale, y: 5 * scale, scale: scale)
        return context.makeImage()!
    }

    // MARK: Sheets

    private static func pixels(of color: Pixel, in image: CGImage) -> Int {
        let data = image.dataProvider!.data! as Data
        return data.withUnsafeBytes { $0.bindMemory(to: Pixel.self).count { $0 == color } }
    }

    /// The gaps are transparent, so the sheet fits light and dark pages.
    private static func sheet(_ images: [CGImage], columns: Int, gap: Int) -> CGImage {
        let (width, height) = (images[0].width, images[0].height), rows = (images.count + columns - 1) / columns
        let context = bitmap(columns * (width + gap) - gap, rows * (height + gap) - gap)
        for (i, image) in images.enumerated() {
            let x = i % columns * (width + gap), y = context.height - height - i / columns * (height + gap)
            context.draw(image, in: CGRect(x: x, y: y, width: width, height: height))
        }
        return context.makeImage()!
    }
}
