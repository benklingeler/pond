import Foundation

/// A snowman on the ice. Each click adds a ball of snow, and the toy ball knocks the head off.
struct Snowman {
    /// From the lowest to the head: the radius, and how high the middle is above the ice.
    private static let balls = [(radius: 8, middle: 8), (radius: 6, middle: 19), (radius: 4, middle: 28)]

    let x: Double
    private var ballCount = 1
    /// The middle of the head after it was knocked off.
    private var fallenHead: (x: Double, y: Double, vx: Double, vy: Double)?

    init(x: Double) { self.x = x }

    var isComplete: Bool { ballCount == Self.balls.count }
    /// How high the middle of the uppermost ball is above the ice.
    var top: Double { Double(Self.balls[ballCount - 1].middle) }

    func contains(_ px: Double, _ py: Double, level: Double) -> Bool {
        if let fallenHead, abs(px - fallenHead.x) < 6, abs(py - fallenHead.y) < 6 { return true }
        return abs(px - x) < 10 && py > level - top - 7 && py < level + 2
    }

    /// Adds the next ball, or puts the head back.
    mutating func grow() {
        ballCount = min(ballCount + 1, Self.balls.count)
        if isComplete { fallenHead = nil }
    }

    mutating func loseHead(toRight: Bool, level: Double) {
        fallenHead = (x, level - top, toRight ? 42 : -42, -12)
        ballCount -= 1
    }

    mutating func step(_ dt: Double, level: Double, range: ClosedRange<Double>) {
        guard var head = fallenHead else { return }
        head.vy += 95 * dt
        head.y += head.vy * dt
        head.x = min(max(head.x + head.vx * dt, range.lowerBound), range.upperBound)
        let lowest = level - Double(Self.balls[2].radius)
        if head.y >= lowest {
            head.y = lowest
            head.vy = 0
            head.vx *= pow(0.25, dt)
        }
        fallenHead = head
    }

    func draw(on canvas: inout Canvas, level: Int, lift: Int, tones: Tones) {
        let middle = Int(x)
        Ice.drawHeap(on: &canvas, x: middle, level: level, tones: tones)
        for (index, ball) in Self.balls.prefix(min(ballCount, 2)).enumerated() {
            drawBall(on: &canvas, x: middle, y: level - ball.middle - (index == ballCount - 1 ? lift : 0), radius: ball.radius, tones: tones)
        }
        guard isComplete || fallenHead != nil else { return }
        let wood = tones.lit(rgb(0x5C4633), gain: 0.4)
        for y in [19, 16] { canvas.fill(middle - 1, level - y, 1, 1, Self.coal) }
        canvas.fill(middle + 6, level - 20, 5, 1, wood)
        canvas.fill(middle + 9, level - 22, 1, 2, wood)
        if let fallenHead {
            drawHead(on: &canvas, x: Int(fallenHead.x), y: Int(fallenHead.y), isUpright: Int((fallenHead.x / 6).rounded(.down)) % 2 == 0, tones: tones)
        } else {
            drawHead(on: &canvas, x: middle, y: level - Self.balls[2].middle - lift, isUpright: true, tones: tones)
        }
        canvas.fill(middle - 5, level - 24, 10, 2, Palette.red)
        canvas.fill(middle + 3, level - 22, 2, 5, Palette.red)
    }

    private func drawBall(on canvas: inout Canvas, x: Int, y: Int, radius: Int, tones: Tones) {
        canvas.disc(x, y, radius: radius, tones.snowShade)
        canvas.disc(x - 1, y - 1, radius: radius - 1, tones.snow.near)
    }

    /// Upside down, the eyes are below the carrot.
    private func drawHead(on canvas: inout Canvas, x: Int, y: Int, isUpright: Bool, tones: Tones) {
        drawBall(on: &canvas, x: x, y: y, radius: Self.balls[2].radius, tones: tones)
        let up = isUpright ? 1 : -1
        for eye in [-2, 1] { canvas.fill(x + eye, y - up, 1, 1, Self.coal) }
        canvas.fill(x - 5, y + up, 5, 1, rgb(0xC97F45))
    }

    private static let coal = rgb(0x141416)
}
