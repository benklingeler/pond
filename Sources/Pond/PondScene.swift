import Foundation

enum Falling { case nothing, snow, rain }

/// The pond of one screen: sky, waves, weather, plants and ducks, drawn into a small canvas.
final class PondScene {
    private struct Wave {
        let level: Double, height: Double, length: Double, speed: Double
    }

    private struct Flake {
        var x: Double, y: Double
        let isNear: Bool, sway: Double
    }

    static let maxCrumbs = 8

    let width: Int
    let height: Int
    var falling = Falling.nothing
    var isNight = false
    var light = SkyLight(at: .now, town: nil)
    var ducks: [Duck] = []
    /// Scene coordinates of the pointer, or nil while it is on another screen.
    var pointer: (x: Double, y: Double)?

    private(set) var time = 0.0
    private var canvas: Canvas
    private var crumbs: [Crumb] = []
    private var flakes: [Flake]
    private let leftEdge: Double
    private let backWaves: [Wave]
    private let frontWave: Wave
    private let deepWaves: [Wave]
    private var nature: Nature

    init(width: Int, height: Int, leftEdge: Int) {
        self.width = width
        self.height = height
        self.leftEdge = Double(leftEdge)
        canvas = Canvas(width: width, height: height)
        let h = Double(height)
        backWaves = [
            Wave(level: h * 0.44, height: 5, length: 52, speed: 0.16),
            Wave(level: h * 0.58, height: 4, length: 41, speed: -0.22),
            Wave(level: h * 0.71, height: 3, length: 33, speed: 0.28),
        ]
        frontWave = Wave(level: h * 0.85, height: 1.6, length: 24, speed: 0.45)
        deepWaves = [
            Wave(level: h * 0.888, height: 1.2, length: 31, speed: 0.2),
            Wave(level: h * 0.933, height: 1.2, length: 37, speed: -0.15),
        ]
        nature = Nature(width: width, height: height, waterLevel: frontWave.level, leftEdge: leftEdge)
        flakes = (0..<width * height / 1700).map { _ in
            Flake(x: .random(in: 0..<Double(width)), y: .random(in: 0..<h * 0.84), isNear: .random(in: 0...2) == 0, sway: .random(in: 0...6))
        }
    }

    private func surface(_ wave: Wave, _ x: Double) -> Double {
        wave.level + wave.height * (sin(x / wave.length + time * wave.speed) + 0.5 * sin(x / (wave.length * 0.43) - time * wave.speed * 1.7))
    }

    func waterline(_ x: Double) -> Double { surface(frontWave, x) }

    private var duckRange: ClosedRange<Double> { leftEdge + 12...Double(width) - 12 }

    // MARK: Care

    func fillPond(with cares: [DuckCare]) {
        ducks = cares.enumerated().map { index, care in
            Duck(kind: DuckKind.flock[index % DuckKind.flock.count], care: care, x: .random(in: Double(width) * 0.35...Double(width) * 0.75))
        }
    }

    /// A click on a duck pets it, a click anywhere else throws a piece of bread.
    func click(x: Double, y: Double) {
        guard !ducks.isEmpty else { return }
        if let duck = ducks.last(where: { $0.contains(x, y, waterline: waterline($0.x)) }) {
            duck.pet(at: time)
        } else {
            dropCrumb(x: x, y: y)
        }
    }

    func feedAll() {
        for duck in ducks { dropCrumb(x: duck.x + .random(in: -14...14), y: waterline(duck.x) - 40) }
    }

    private func dropCrumb(x: Double, y: Double) {
        guard crumbs.count < Self.maxCrumbs else { return }
        let x = min(max(x, duckRange.lowerBound), duckRange.upperBound)
        crumbs.append(Crumb(x: x, y: min(y, waterline(x) - 1)))
        ducks.forEach { $0.startle(at: time) }
    }

    func sleepAll() {
        crumbs = []
        ducks.forEach { $0.sleep(until: time + 30) }
    }

    // MARK: Motion

    func step(_ dt: Double) {
        time += dt
        stepFlakes(dt)
        nature.step(dt)
        for crumb in crumbs {
            crumb.age += dt
            let water = waterline(crumb.x)
            if crumb.isFloating {
                crumb.y = water
            } else {
                crumb.y += 45 * dt
                crumb.isFloating = crumb.y >= water
            }
        }
        crumbs.removeAll { $0.age > 45 }

        var free = crumbs
        for duck in ducks {
            let nearest = free.min { abs($0.x - duck.x) < abs($1.x - duck.x) }
            if duck.mode != .sleeping, let nearest { free.removeAll { $0 === nearest } }
            let others = ducks.filter { $0 !== duck }.map(\.x)
            if let eaten = duck.step(dt, time: time, range: duckRange, others: others, crumb: nearest, pointer: pointer, isNight: isNight) {
                crumbs.removeAll { $0 === eaten }
            }
        }
    }

    private func stepFlakes(_ dt: Double) {
        guard falling != .nothing else { return }
        for i in flakes.indices {
            if falling == .snow {
                flakes[i].y += (flakes[i].isNear ? 4.5 : 2.6) * dt
                flakes[i].x += sin(time * 0.7 + flakes[i].sway) * 1.2 * dt
            } else {
                flakes[i].y += (flakes[i].isNear ? 62 : 46) * dt
            }
            if flakes[i].y > waterline(flakes[i].x) {
                flakes[i].y = -3
                flakes[i].x = .random(in: 0..<Double(width))
            }
        }
    }

    // MARK: Drawing

    func render() -> Canvas {
        canvas.clear(Palette.sky)
        light.draw(on: &canvas, leftEdge: Int(leftEdge), horizon: backWaves[0].level)
        for (wave, color) in zip(backWaves, Palette.backWaves) { drawWave(wave, color) }
        if falling != .nothing {
            for flake in flakes {
                canvas.fill(Int(flake.x), Int(flake.y), 1, falling == .rain ? 3 : 1, flake.isNear ? Palette.flakeNear : Palette.flakeFar)
            }
        }
        nature.drawReeds(on: &canvas, waterline: waterline, time: time)
        for duck in ducks { duck.draw(on: &canvas, waterline: Int(waterline(duck.x)), time: time) }
        let surface = drawWave(frontWave, Palette.water)
        for (wave, color) in zip(deepWaves, Palette.deepWater) { drawWave(wave, color) }
        nature.drawUnderWater(on: &canvas, time: time)
        for (x, y) in surface.enumerated() where !isBehindDuck(x) { canvas.fill(x, y, 1, 1, Palette.crest) }
        nature.drawPads(on: &canvas, waterline: waterline)
        for crumb in crumbs { canvas.fill(Int(crumb.x), Int(crumb.y) - 1, 2, 2, rgb(0xC9A26A)) }
        return canvas
    }

    /// Fills whole rows below the lowest point of the wave, which is much faster than column by column.
    @discardableResult
    private func drawWave(_ wave: Wave, _ color: Pixel) -> [Int] {
        let tops = (0..<width).map { Int(surface(wave, Double($0))) }
        let lowest = tops.max() ?? height
        for (x, top) in tops.enumerated() { canvas.fill(x, top, 1, lowest - top, color) }
        canvas.fill(0, lowest, width, height - lowest, color)
        return tops
    }

    /// The bright crest would cut through a swimming duck.
    private func isBehindDuck(_ x: Int) -> Bool {
        ducks.contains { abs(Double(x) - $0.x) < ($0.kind.isSmall ? 4 : 6) }
    }
}
