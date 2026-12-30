import Foundation

/// What is in the sky besides the sun and the moon: stars, clouds, snow and rain.
struct Sky {
    enum Falling { case nothing, snow, rain }

    private struct Star {
        let x: Int, y: Int, phase: Double
    }

    private struct Cloud {
        var x: Double
        let y: Double, width: Double, speed: Double
    }

    private struct Flake {
        var x: Double, y: Double
        let isNear: Bool, sway: Double
    }

    static let maxClouds = 6

    var falling = Falling.nothing
    var cloudCount = 0

    private let width: Double
    private let stars: [Star]
    private var clouds: [Cloud]
    private var flakes: [Flake]
    /// Pixels per second that everything light is blown to the side.
    private(set) var wind = 0.0

    init(width: Int, height: Int, horizon: Double) {
        self.width = Double(width)
        let w = Double(width), h = Double(height)
        stars = (0..<width * height / 5200).map { _ in
            Star(x: .random(in: 0..<width), y: .random(in: 0..<max(1, Int(horizon))), phase: .random(in: 0...6))
        }
        // Spread over the sky, so that also the first two do not stand together.
        clouds = [0.62, 0.2, 0.9, 0.42, 0.05, 0.76].map { share in
            Cloud(x: share * w, y: h * .random(in: 0.06...0.27), width: .random(in: 44...84), speed: .random(in: 0.5...1.1))
        }
        flakes = (0..<width * height / 1700).map { _ in
            Flake(x: .random(in: 0..<w), y: .random(in: 0..<h * 0.84), isNear: .random(in: 0...2) == 0, sway: .random(in: 0...6))
        }
    }

    mutating func blow(_ speed: Double) { wind = speed }

    /// The lower edge and the middle of the cloud at this point, if there is one.
    func cloud(atX x: Double, y: Double) -> (x: Double, y: Double, width: Double)? {
        clouds.prefix(cloudCount).first { abs($0.x - x) < $0.width / 2 && y > $0.y - 13 && y < $0.y + 3 }.map { ($0.x, $0.y, $0.width) }
    }

    mutating func step(_ dt: Double, time: Double, waterline: (Double) -> Double) {
        wind *= pow(0.35, dt)
        if abs(wind) < 0.5 { wind = 0 }
        for i in clouds.indices {
            clouds[i].x += (clouds[i].speed + wind * 0.35) * dt
            let edge = clouds[i].width / 2 + 2
            if clouds[i].x > width + edge { clouds[i].x = -edge } else if clouds[i].x < -edge { clouds[i].x = width + edge }
        }
        guard falling != .nothing else { return }
        for i in flakes.indices {
            if falling == .snow {
                flakes[i].y += (flakes[i].isNear ? 4.5 : 2.6) * dt
                flakes[i].x += (sin(time * 0.7 + flakes[i].sway) * 1.2 + wind * (flakes[i].isNear ? 1 : 0.7)) * dt
            } else {
                flakes[i].y += (flakes[i].isNear ? 62 : 46) * dt
                flakes[i].x += wind * 0.6 * dt
            }
            if flakes[i].x < 0 { flakes[i].x += width } else if flakes[i].x >= width { flakes[i].x -= width }
            if flakes[i].y > waterline(flakes[i].x) {
                flakes[i].y = -3
                flakes[i].x = .random(in: 0..<width)
            }
        }
    }

    func drawStars(on canvas: inout Canvas, tones: Tones, time: Double) {
        guard tones.day < 0.6, cloudCount < 3 else { return }
        let color = mix(tones.star, tones.sky, tones.day / 0.6), dim = mix(color, tones.sky, 0.55)
        for star in stars { canvas.fill(star.x, star.y, 1, 1, sin(time * 0.8 + star.phase) > 0.3 ? color : dim) }
    }

    /// The cloud under the pointer gets a little brighter.
    func drawClouds(on canvas: inout Canvas, tones: Tones, hover: (x: Double, y: Double)?) {
        let target = hover.flatMap { self.cloud(atX: $0.x, y: $0.y) }
        for cloud in clouds.prefix(cloudCount) {
            let y = Int(cloud.y), isHovered = target.map { $0.x == cloud.x && $0.y == cloud.y } ?? false
            let color = isHovered ? mix(tones.cloud, rgb(0xFFFFFF), 0.12 + 0.3 * tones.day) : tones.cloud
            for (offset, share, top, height) in [(0.0, 1.0, 0, 3), (0.0, 0.84, -3, 3), (0.24, 0.24, -6, 3), (-0.1, 0.46, -7, 4), (-0.1, 0.3, -10, 3)] {
                let half = cloud.width * share / 2
                canvas.fill(Int(cloud.x + cloud.width * offset - half), y + top, Int(half * 2), height, color)
            }
        }
    }

    func drawFalling(on canvas: inout Canvas, tones: Tones) {
        guard falling != .nothing else { return }
        let colors = falling == .rain ? tones.rain : tones.snow, height = falling == .rain ? 3 : 1
        for flake in flakes { canvas.fill(Int(flake.x), Int(flake.y), 1, height, flake.isNear ? colors.near : colors.far) }
    }
}
