import Foundation

/// How well a duck is doing. Both values go from 0 to 1 and fall slowly, also while the app is closed.
/// The same duck swims on every screen, so its twins share one object.
nonisolated final class DuckCare: Codable {
    var fullness: Double
    var affection: Double

    init(fullness: Double = 0.8, affection: Double = 0.6) {
        self.fullness = fullness
        self.affection = affection
    }

    var isHungry: Bool { fullness < 0.25 }
    var isGrumpy: Bool { fullness * 0.6 + affection * 0.4 < 0.3 }

    func pass(_ seconds: Double) {
        fullness = max(0, fullness - seconds / (10 * 3600))
        affection = max(0, affection - seconds / (24 * 3600))
    }
}

enum DuckKind {
    case mallard, gray, white, duckling

    /// The order in which ducks join the pond.
    static let flock: [DuckKind] = [.mallard, .gray, .duckling, .white, .duckling]

    var isSmall: Bool { self == .duckling }

    var colors: [Character: Pixel] {
        switch self {
        case .mallard: ["h": rgb(0x4F7A5F), "n": rgb(0xC9C9CC), "o": rgb(0x8E8E93), "w": rgb(0x69696F), "b": Palette.amber, "k": rgb(0x141416)]
        case .gray: ["h": rgb(0x7C7C82), "n": rgb(0x7C7C82), "o": rgb(0x7C7C82), "w": rgb(0x5D5D63), "b": Palette.amber, "k": rgb(0x141416)]
        case .white: ["h": rgb(0xC6C6CA), "n": rgb(0xC6C6CA), "o": rgb(0xC6C6CA), "w": rgb(0x9C9CA2), "b": Palette.amber, "k": rgb(0x141416)]
        case .duckling: ["h": rgb(0xBFA45E), "o": rgb(0xBFA45E), "w": rgb(0x95804A), "b": rgb(0xC97F45), "k": rgb(0x141416)]
        }
    }

    var head: Sprite { isSmall ? Self.smallHead : Self.bigHead }
    var body: Sprite { isSmall ? Self.smallBody : Self.bigBody }
    var asleep: Sprite { isSmall ? Self.smallAsleep : Self.bigAsleep }
    /// Where the head sits on the body, for a duck that looks to the right.
    var headX: Int { isSmall ? 4 : 9 }
    var height: Int { isSmall ? 8 : 12 }

    private static let bigHead = Sprite([".hhhh..", "hhhhhh.", "hhhkhbb", "hhhhhbb", ".hhhh..", ".nnnn.."])
    private static let bigBody = Sprite(["oo............", "ooo..ooooooooo", "ooooowwwwwoooo", ".ooowwwwwwwooo", ".ooowwwwwwoooo", "..oooowwwooooo", "...oooooooooo."])
    private static let bigAsleep = Sprite([
        ".....hhhhh....", "....hhhhhhh...", "oo..hhhhhhhn..", "ooo.hkkhhhnno.", "oooowhhhhwoooo", ".ooowwwwwwwooo", ".ooowwwwwwoooo", "..oooowwwooooo", "...oooooooooo.",
    ])
    private static let smallHead = Sprite([".hhh..", "hhkhb.", "hhhhbb", ".hhh.."])
    private static let smallBody = Sprite(["o........", "oo.ooooo.", "ooowwoooo", ".oowwwooo", "..oooooo."])
    private static let smallAsleep = Sprite(["...hhh...", "o.hhhhh..", "oohkkhooo", "ooowwoooo", ".oowwwooo", "..oooooo."])
}

final class Duck {
    /// `swimming` is walking while the pond is frozen, and only there a duck is ever `tumbled`.
    enum Mode { case idle, swimming, eating, sleeping, tumbled }
    enum Event { case ate(Crumb), reachedToy }

    let kind: DuckKind
    let care: DuckCare
    var x: Double
    var facesRight = Bool.random()
    var heart = 0.0

    private(set) var mode = Mode.idle
    private var modeEnds = Double.random(in: 1...6)
    private var goal = 0.0
    private let phase = Double.random(in: 0...6)

    init(kind: DuckKind, care: DuckCare, x: Double) {
        self.kind = kind
        self.care = care
        self.x = x
    }

    func sleep(until time: Double) {
        mode = .sleeping
        modeEnds = time
    }

    func pet(at time: Double) {
        care.affection = min(1, care.affection + 0.2)
        heart = 1
        mode = .idle
        modeEnds = time + 4
    }

    func startle(at time: Double) {
        guard mode == .sleeping else { return }
        mode = .idle
        modeEnds = time + 2
    }

    /// Falls over and gets up again at `time`.
    func tumble(until time: Double) {
        mode = .tumbled
        modeEnds = time
    }

    private func pickGoal(range: ClosedRange<Double>, others: [Double]) -> Double {
        let spots = (0..<6).map { _ in min(max(x + .random(in: -70...70), range.lowerBound), range.upperBound) }
        func room(_ spot: Double) -> Double { others.map { abs($0 - spot) }.min() ?? .infinity }
        return spots.first { room($0) > 20 } ?? spots.max { room($0) < room($1) } ?? x
    }

    /// Moves the duck on. `toy` is where the ball floats while somebody plays with it, `sight` a place to look at something from.
    func step(
        _ dt: Double, time: Double, range: ClosedRange<Double>, others: [Double], crumb: Crumb?, toy: Double?, sight: (place: Double, x: Double)?,
        pointer: (x: Double, y: Double)?, isNight: Bool
    ) -> Event? {
        heart = max(0, heart - dt * 0.6)

        if mode == .tumbled {
            guard time > modeEnds else { return nil }
            mode = .idle
            modeEnds = time + 1
        }

        if mode == .eating {
            guard time > modeEnds else { return nil }
            mode = .idle
            modeEnds = time + 1
            care.fullness = min(1, care.fullness + 0.15)
            return crumb.map(Event.ate)
        }
        if mode != .sleeping, let crumb, crumb.isFloating {
            // The beak has to reach the crumb, not the middle of the duck.
            let reach = kind.isSmall ? 5.0 : 8.0
            let distance = crumb.x - x
            if abs(distance) > 0.5 { facesRight = distance > 0 }
            if abs(distance) <= reach {
                mode = .eating
                modeEnds = time + 1.6
            } else {
                mode = .swimming
                goal = crumb.x
                x += (distance > 0 ? 1 : -1) * min(13 * dt, abs(distance) - reach + 0.4)
            }
            return nil
        }
        if mode != .sleeping, !care.isGrumpy, let toy, abs(toy - x) < 130 {
            let distance = toy - x
            if abs(distance) > 0.5 { facesRight = distance > 0 }
            if abs(distance) <= 9 {
                mode = .idle
                modeEnds = time + 1
                care.affection = min(1, care.affection + 0.032 * dt)
                return .reachedToy
            }
            mode = .swimming
            goal = toy
            x += (distance > 0 ? 1 : -1) * (kind.isSmall ? 13 : 10) * dt
            return nil
        }
        if mode != .sleeping, !care.isGrumpy, let sight {
            let distance = sight.place - x
            if abs(distance) > 1 {
                mode = .swimming
                goal = sight.place
                facesRight = distance > 0
                x += (distance > 0 ? 1 : -1) * min(18 * dt, abs(distance))
            } else {
                if mode == .swimming {
                    heart = 1
                    care.affection = min(1, care.affection + 0.05)
                }
                mode = .idle
                modeEnds = time + 1
                facesRight = sight.x > x
            }
            return nil
        }
        if mode == .swimming {
            let distance = goal - x, stride = (care.isGrumpy ? 2.5 : 5) * dt
            if abs(distance) <= stride || !range.contains(goal) {
                mode = .idle
                modeEnds = time + .random(in: 3...12)
            } else {
                facesRight = distance > 0
                x += distance > 0 ? stride : -stride
            }
        } else if time > modeEnds {
            let isCrowded = others.contains { abs($0 - x) < 14 }
            if !isCrowded, isNight || (mode == .idle && Double.random(in: 0...1) < 0.2) {
                sleep(until: time + .random(in: 25...70))
            } else {
                mode = .swimming
                goal = pickGoal(range: range, others: others)
            }
        }
        if mode == .idle, let pointer, abs(pointer.x - x) < 45, abs(pointer.x - x) > 6 {
            facesRight = (pointer.x > x) != care.isGrumpy
        }
        return nil
    }

    func contains(_ px: Double, _ py: Double, waterline: Double) -> Bool {
        abs(px - x) < (kind.isSmall ? 7 : 10) && py > waterline - Double(kind.height) - 2 && py < waterline + 5
    }

    /// On the ice a duck stands on its feet. `isSnowedOn` gives a sleeping one a cap of snow.
    func draw(on canvas: inout Canvas, waterline: Int, time: Double, tones: Tones, isOnIce: Bool, isSnowedOn: Bool) {
        var colors = kind.colors
        if kind == .white {
            // In front of the light fog its white has to be brighter.
            for part in ["h", "n", "o"] as [Character] { colors[part] = mix(rgb(0xC6C6CA), rgb(0xFAFAF8), tones.day) }
        }
        if (time + phase).truncatingRemainder(dividingBy: 4.7) < 0.2 { colors["k"] = colors["h"] }
        if mode == .sleeping { colors["k"] = kind.colors["k"] }

        // In the water the lowest row of the body does not show. On the ice the feet do, and a step lifts the body a little.
        let isUp = isOnIce && mode != .sleeping && mode != .tumbled, isStepping = mode == .swimming && Int(time * 5 + phase) % 2 == 0
        let body = kind.body, bottom = !isOnIce ? waterline + 1 : isUp ? waterline - (kind.isSmall ? 1 : 2) - (isStepping ? 1 : 0) : waterline
        let left = Int(x.rounded()) - body.width / 2
        if isUp { drawLegs(on: &canvas, left: left, from: bottom, to: waterline, isStepping: isStepping, color: colors["b"]!) }
        if mode == .tumbled, isOnIce {
            drawTumbled(on: &canvas, left: left, ground: waterline, time: time, colors: colors)
        } else if mode == .sleeping {
            canvas.sprite(kind.asleep, x: left, y: bottom - kind.asleep.height, flipped: !facesRight, colors: colors)
            if isSnowedOn {
                let (column, width) = kind.isSmall ? (3, 3) : (5, 5)
                canvas.fill(facesRight ? left + column : left + body.width - column - width, bottom - kind.asleep.height - 1, width, 1, tones.snow.near)
            }
            let rise = (time * 0.35 + phase).truncatingRemainder(dividingBy: 1)
            canvas.text("Z", x: left + body.width + Int(rise * 3), y: bottom - kind.asleep.height - 4 - Int(rise * 6), color: tones.faint)
        } else {
            canvas.sprite(body, x: left, y: bottom - body.height, flipped: !facesRight, colors: colors)
            let dips = mode == .eating && Int(time * 3) % 2 == 0
            let nods = mode == .swimming && Int(time * 2.5 + phase) % 2 == 0
            let forward = dips ? 2 : nods ? 1 : 0
            let headLeft = facesRight ? left + kind.headX + forward : left + body.width - kind.headX - kind.head.width - forward
            canvas.sprite(kind.head, x: headLeft, y: bottom - kind.height + (dips ? kind.head.height - 1 : 0), flipped: !facesRight, colors: colors)
        }

        let above = bottom - kind.height - 8
        if heart > 0 {
            canvas.sprite(Self.heartSprite, x: left + 4, y: above - Int((1 - heart) * 6), colors: ["#": care.isGrumpy ? tones.faint : Palette.red])
        } else if care.isHungry, mode != .sleeping, (time + phase).truncatingRemainder(dividingBy: 14) < 4 {
            canvas.sprite(Self.breadSprite, x: left + 4, y: above, colors: ["#": rgb(0x8A6A3E), "+": rgb(0xC9A26A)])
        }
    }

    private func drawLegs(on canvas: inout Canvas, left: Int, from top: Int, to ground: Int, isStepping: Bool, color: Pixel) {
        let middle = kind.body.width / 2, stride = mode == .swimming ? (isStepping ? [-2, 4] : [0, 2]) : [-1, 2]
        for step in stride {
            let leg = facesRight ? left + middle + step : left + kind.body.width - 1 - middle - step
            canvas.fill(leg, top, 1, ground - top, color)
            canvas.fill(facesRight ? leg : leg - 1, ground - 1, 2, 1, color)
        }
    }

    /// A big duck lies on its belly, a small one on its back with the feet in the air.
    private func drawTumbled(on canvas: inout Canvas, left: Int, ground: Int, time: Double, colors: [Character: Pixel]) {
        let body = kind.body, head = kind.head, orange = colors["b"]!
        func column(_ x: Int, width: Int = 1) -> Int { facesRight ? left + x : left + body.width - x - width }
        guard kind.isSmall else {
            canvas.fill(column(-2, width: 3), ground - 2, 3, 1, orange)
            canvas.sprite(body, x: left, y: ground - body.height, flipped: !facesRight, colors: colors)
            return canvas.sprite(head, x: column(kind.headX + 3, width: head.width), y: ground - kind.height + 3, flipped: !facesRight, colors: colors)
        }
        for (sprite, offset) in [(body, 0), (head, kind.headX + 3)] {
            for dot in sprite.dots { canvas.fill(column(offset + dot.x), ground - 1 - dot.y, 1, 1, colors[dot.key] ?? orange) }
        }
        let kick = Int(time * 5) % 2
        for (foot, rise) in [(2, 3 - kick), (5, 2 + kick)] {
            canvas.fill(column(foot), ground - body.height - rise, 1, rise, orange)
            canvas.fill(column(foot, width: 2), ground - body.height - rise, 2, 1, orange)
        }
    }

    private static let heartSprite = Sprite([".#.#.", "#####", "#####", ".###.", "..#.."])
    private static let breadSprite = Sprite([".#####.", "#+++++#", "#+++++#", ".#+++#.", ".#####."])
}

final class Crumb {
    let x: Double
    var y: Double
    var isFloating = false
    var age = 0.0

    init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}
