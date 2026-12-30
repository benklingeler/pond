import AppKit
import SwiftUI

/// Icon, banner and link preview. The rules are in BRAND.md.
enum Brand {
    static let night = rgb(Tones.nightSky)
    static let moonlight = rgb(0xC9C9CC)

    /// The name in the shapes of the clock.
    private static let letters = [
        Sprite(letter("########.", "#########", ["##.....##", "##.....##", "##.....##", "##.....##", "##.....##", "#########", "########."] + Array(repeating: "##.......", count: 7))),
        Sprite(letter("..#####..", ".#######.", Array(repeating: "##.....##", count: 12) + [".#######.", "..#####.."])),
        Sprite(letter("##.....##", "###....##", ["###....##", "####...##", "##.#...##", "##.##..##", "##.##..##", "##..#..##", "##..##.##", "##..##.##", "##...#.##", "##...####", "##....###", "##....###", "##.....##", "##.....##"])),
        Sprite(letter("#######..", "########.", Array(repeating: "##.....##", count: 12) + ["########.", "#######.."])),
    ]

    private static func letter(_ first: String, _ second: String, _ rest: [String]) -> [String] { [first, second] + rest }

    static func wordmark(on canvas: inout Canvas, x: Int, y: Int, color: Pixel = moonlight) {
        for (i, letter) in letters.enumerated() { canvas.sprite(letter, x: x + i * 12, y: y, colors: ["#": color]) }
    }

    // MARK: Icon

    /// A mallard in front of the moon, 32 pixels wide. Small icons show the duck alone on 18 pixels.
    private static func drawing(isSmall: Bool) -> Canvas {
        let size = isSmall ? 18 : 32, water = isSmall ? 13 : 22
        var canvas = Canvas(width: size, height: size)
        canvas.clear(night)
        if !isSmall {
            let radius = 6, x = 22, y = 8
            for row in -radius...radius {
                let half = Int((pow(Double(radius) + 0.5, 2) - Double(row * row)).squareRoot())
                canvas.fill(x - half, y + row, half * 2 + 1, 1, rgb(0x5B5C64))
            }
            for (x, y, width) in [(20, 5, 2), (24, 8, 2), (21, 10, 1)] { canvas.fill(x, y, width, 1, rgb(0x484951)) }
            for (x, y) in [(5, 5), (11, 9), (4, 14), (14, 3), (29, 17)] { canvas.fill(x, y, 1, 1, rgb(0x8C8C92)) }
        }
        canvas.fill(0, water, size, size, rgb(0x1B252E))
        canvas.fill(0, water, size, 1, rgb(0x4A5966))
        if !isSmall {
            canvas.fill(0, 28, size, size, rgb(0x141B21))
            for (y, x, width) in [(25, 19, 7), (27, 20, 5), (29, 21, 3)] { canvas.fill(x, y, width, 1, rgb(0x4C525B)) }
        }
        let duck = DuckKind.mallard, x = isSmall ? 1 : 6
        canvas.sprite(duck.body, x: x, y: water + 2 - duck.body.height, colors: duck.colors)
        canvas.sprite(duck.head, x: x + duck.headX, y: water + 2 - duck.height, colors: duck.colors)
        return canvas
    }

    /// On the grid of Apple: a tile of 832 in 1024, flat, because macOS draws its own shadow and rim.
    static func icon(side: Int) -> CGImage {
        let large = bitmap(1024, 1024), drawing = drawing(isSmall: side <= 64)
        let tile = CGRect(x: 96, y: 96, width: 832, height: 832)
        large.addPath(RoundedRectangle(cornerRadius: 187, style: .continuous).path(in: tile).cgPath)
        large.clip()
        large.draw(drawing.image()!, in: tile)
        guard side < 1024 else { return large.makeImage()! }
        let small = bitmap(side, side)
        small.interpolationQuality = .high
        small.draw(large.makeImage()!, in: CGRect(x: 0, y: 0, width: side, height: side))
        return small.makeImage()!
    }

    // MARK: Wide pictures

    static func banner() -> CGImage { nightPond(width: 440, height: 150, scale: 3) { wordmark(on: &$0, x: 28, y: 34) } }

    /// GitHub shows it for a link to the repository. It is set by hand under Settings, General, Social preview.
    static func social() -> CGImage {
        nightPond(width: 320, height: 160, scale: 4) {
            wordmark(on: &$0, x: 24, y: 28)
            $0.text("DUCKS ON YOUR DESKTOP", x: 24, y: 54, color: moonlight)
        }
    }

    private static func nightPond(width: Int, height: Int, scale: Int, write: (inout Canvas) -> Void) -> CGImage {
        let stage = Stage(width: width, height: height)
        stage.set(hour: 24.5, code: 0, temperature: 9)
        stage.run(seconds: 2)
        var canvas = stage.scene.render()
        write(&canvas)
        let context = bitmap(width * scale, height * scale)
        place(canvas, on: context, x: 0, y: 0, scale: scale)
        return context.makeImage()!
    }

    static func write(to folder: String, iconset: String) {
        try! FileManager.default.createDirectory(atPath: iconset, withIntermediateDirectories: true)
        for points in [16, 32, 128, 256, 512] {
            save(icon(side: points), "\(iconset)/icon_\(points)x\(points).png")
            save(icon(side: points * 2), "\(iconset)/icon_\(points)x\(points)@2x.png")
        }
        save(icon(side: 1024), "\(folder)/icon.png")
        save(banner(), "\(folder)/banner.png")
        save(social(), "\(folder)/social.png")
    }
}
