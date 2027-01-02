import Foundation

/// Small short-lived things: splashes, bubbles, insects, gusts and shooting stars.
struct Particle {
    enum Kind { case drop, bubble, insect, streak }

    let kind: Kind
    var x: Double, y: Double
    var vx: Double, vy: Double
    var life: Double
    let color: Pixel
    var width = 1, height = 1
    var blinks = false

    /// `floor` is the water surface at the particle.
    mutating func step(_ dt: Double, floor: Double) {
        life -= dt
        // A random walk grows with the root of the time, so this keeps it equally wide at every frame rate.
        let wobble = (8 * dt).squareRoot()
        switch kind {
        case .drop:
            vy += 90 * dt
            if vy > 0, y > floor { life = 0 }
        case .bubble:
            vx = .random(in: -4...4) / wobble
            if y < floor + 1 { life = 0 }
        case .insect:
            vx = min(max(vx + .random(in: -9...9) * wobble, -16), 16)
            vy = min(max(vy + .random(in: -7...7) * wobble, -9), 6)
            if y > floor - 8 { vy = -6 }
        case .streak: break
        }
        x += vx * dt
        y += vy * dt
    }

    func draw(on canvas: inout Canvas) {
        if blinks, Int(life * 3) % 3 == 0 { return }
        canvas.fill(Int(x), Int(y), width, height, color)
    }

    static func splash(x: Double, y: Double, count: Int, color: Pixel) -> [Particle] {
        (0..<count).map { _ in Particle(kind: .drop, x: x, y: y - 1, vx: .random(in: -22...22), vy: .random(in: -36 ... -14), life: 2, color: color) }
    }

    static func bubbles(x: Double, y: Double, count: Int, color: Pixel) -> [Particle] {
        (0..<count).map { _ in
            let size = Int.random(in: 1...2)
            return Particle(
                kind: .bubble, x: x + .random(in: -5...5), y: y + .random(in: -4...6), vx: 0, vy: .random(in: -18 ... -9), life: 9, color: color,
                width: size, height: size)
        }
    }
}

/// The frog sits on the lily pads. It hops to a pad nearby and dives to one farther away. Over the ice it hops all the way.
struct Frog {
    private enum State {
        case sitting(until: Double)
        /// To the pad it is heading for, or into the water on the way there.
        case leaping(from: (x: Double, y: Double), to: (x: Double, y: Double), share: Double, dives: Bool)
        case diving(until: Double)
    }

    private(set) var pad: Int
    private var state: State
    private(set) var x = 0.0
    private(set) var y = 0.0
    private var facesRight = true

    init(pad: Int) {
        self.pad = pad
        state = .sitting(until: .random(in: 20...60))
    }

    var isResting: Bool { if case .sitting = state { true } else { false } }

    func contains(_ px: Double, _ py: Double) -> Bool { isResting && abs(px - x) < 7 && py > y - 9 && py < y + 2 }

    mutating func look(toX px: Double) { if isResting, abs(px - x) > 3 { facesRight = px > x } }

    /// `spots` are the places on the pads.
    mutating func leap(to target: Int, spots: [(x: Double, y: Double)], isFrozen: Bool) {
        guard isResting, target != pad, spots.indices.contains(target) else { return }
        pad = target
        leap(toward: spots[target], isFrozen: isFrozen)
    }

    private mutating func leap(toward goal: (x: Double, y: Double), isFrozen: Bool) {
        let distance = goal.x - x, isFar = abs(distance) > 75, side = distance > 0 ? 1.0 : -1.0
        facesRight = distance > 0
        let landing = !isFar ? goal : isFrozen ? (x + side * 40, goal.y) : (x + side * 22, y + 5)
        state = .leaping(from: (x, y), to: landing, share: 0, dives: isFar && !isFrozen)
    }

    /// Returns the place of a splash, if it just went into the water or came out of it.
    mutating func step(_ dt: Double, time: Double, spots: [(x: Double, y: Double)], isFrozen: Bool) -> (x: Double, y: Double)? {
        switch state {
        case .sitting(let end):
            (x, y) = spots[pad]
            if time > end {
                let near = spots.indices.filter { $0 != pad && abs(spots[$0].x - x) <= 75 }
                state = .sitting(until: time + .random(in: 25...90))
                if let next = Bool.random() ? near.randomElement() : spots.indices.filter({ $0 != pad }).randomElement() {
                    leap(to: next, spots: spots, isFrozen: isFrozen)
                }
            }
        case .leaping(let from, let to, let share, let dives):
            let share = share + dt / 0.75
            guard share < 1 else {
                (x, y) = to
                if !dives, x != spots[pad].x {
                    leap(toward: spots[pad], isFrozen: isFrozen)
                    return nil
                }
                state = dives ? .diving(until: time + 2.5) : .sitting(until: time + .random(in: 25...90))
                return dives ? to : nil
            }
            x = from.x + (to.x - from.x) * share
            y = from.y + (to.y - from.y) * share - 17 * sin(.pi * share)
            state = .leaping(from: from, to: to, share: share, dives: dives)
        case .diving(let end):
            guard time > end else { return nil }
            let goal = spots[pad]
            x = goal.x + (facesRight ? -18 : 18)
            y = goal.y + 5
            state = .leaping(from: (x, y), to: goal, share: 0, dives: false)
            return (x, y)
        }
        return nil
    }

    /// In winter it wears a scarf.
    func draw(on canvas: inout Canvas, time: Double, isWinter: Bool) {
        if case .diving = state { return }
        let sprite = isResting ? Self.sitting : Self.stretched, skin = rgb(0x5C8A52)
        let isBlinking = time.truncatingRemainder(dividingBy: 5.3) < 0.25
        canvas.sprite(
            sprite, x: Int(x) - sprite.width / 2, y: Int(y) - sprite.height, flipped: !facesRight,
            colors: ["#": skin, "o": rgb(0x8AA870), "k": isBlinking ? skin : rgb(0x101011), "e": rgb(0x73A067)])
        guard isWinter else { return }
        canvas.fill(Int(x) - 3, Int(y) - 3, 6, 1, Palette.red)
        canvas.fill(Int(x) + (facesRight ? -4 : 3), Int(y) - 2, 1, 3, Palette.red)
    }

    private static let sitting = Sprite(["....ee..", "...#ke#.", "..#####.", ".#####oo", "##.##oo.", "###.##.#"])
    private static let stretched = Sprite([".......ee.", "..#####k##", ".######ooo", "##..#oo.#.", "#.....#..#"])
}

/// A ball on the water. A click kicks it away, then the ducks swim after it for a while.
struct Ball {
    private static let gravity = 95.0

    private(set) var x: Double
    private(set) var y = 0.0
    private var vx = 0.0
    private var vy = 0.0
    private var isFlying = false
    private(set) var playUntil = 0.0

    init(x: Double) { self.x = x }

    func contains(_ px: Double, _ py: Double) -> Bool { abs(px - x) < 7 && abs(py - (y - 3)) < 8 }

    /// It flies at the `target` if that is close enough on the side it is kicked to.
    mutating func kick(fromX px: Double, time: Double, target: (x: Double, y: Double)? = nil) {
        let side = px > x ? -1.0 : 1.0
        playUntil = time + 16
        guard let target, case let distance = (target.x - x) * side, (8...130).contains(distance) else {
            return push(side, strength: .random(in: 34...48), lift: 52)
        }
        let flight = max(0.6, distance / 90)
        push(side, strength: distance / flight, lift: (y - 3 - target.y) / flight + Self.gravity / 2 * (flight + 1 / PondScene.framesPerSecond))
    }

    mutating func bounceOff() {
        vx *= -0.35
        vy = 0
    }

    /// Whether it flew past this point on its way from `oldX`.
    func hits(_ target: (x: Double, y: Double), from oldX: Double) -> Bool {
        isFlying && oldX != x && (oldX - target.x) * (x - target.x) <= 0 && abs(y - 3 - target.y) < 9
    }

    /// A duck pushes it with the beak.
    mutating func nudge(toRight: Bool) { push(toRight ? 1 : -1, strength: .random(in: 14...22), lift: 20) }

    var isMovable: Bool { !isFlying }

    private mutating func push(_ side: Double, strength: Double, lift: Double) {
        vx = side * strength
        vy = -lift
        y -= 1
        isFlying = true
    }

    /// Returns true when it falls into the water.
    mutating func step(_ dt: Double, water: Double, range: ClosedRange<Double>) -> Bool {
        x += vx * dt
        if x < range.lowerBound || x > range.upperBound {
            x = min(max(x, range.lowerBound), range.upperBound)
            vx = -vx * 0.7
        }
        guard isFlying else {
            vx *= pow(0.45, dt)
            y = water + 1
            return false
        }
        vy += Self.gravity * dt
        y += vy * dt
        guard y >= water + 1, vy > 0 else { return false }
        isFlying = false
        return true
    }

    func draw(on canvas: inout Canvas, lift: Int, tones: Tones) {
        // It rolls while it moves.
        let isUpright = Int((x / 5).rounded(.down)) % 2 == 0
        canvas.sprite(
            isUpright ? Self.upright : Self.turned, x: Int(x) - 3, y: Int(y) - 7 - lift, colors: ["r": rgb(0xB0605A), "w": mix(rgb(0xB9B6AE), rgb(0xF5F3EE), tones.day)])
    }

    private static let upright = Sprite(["..rrr..", ".wrrrw.", "wwrrrww", "wwrrrww", "wwrrrww", ".wrrrw.", "..rrr.."])
    private static let turned = Sprite(["..www..", ".wwwww.", "rrrrrrr", "rrrrrrr", "rrrrrrr", ".wwwww.", "..www.."])
}
