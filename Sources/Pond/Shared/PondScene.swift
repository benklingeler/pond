import Foundation

/// The pond of one screen: sky, waves, weather, plants and animals, drawn into a small canvas.
final class PondScene {
    private struct Wave {
        let level: Double, height: Double, length: Double, speed: Double
    }

    /// How often `step` is called while the pond moves.
    static let framesPerSecond = 30.0
    private static let maxCrumbs = 8
    private static let maxParticles = 90

    let width: Int
    let height: Int
    var isNight = false
    var light = SkyLight(at: .now, town: nil) { didSet { mixTones() } }
    var tint = 1.0 { didSet { mixTones() } }
    var ducks: [Duck] = []
    /// Scene coordinates of the pointer, or nil while it is on another screen.
    var pointer: (x: Double, y: Double)?
    /// The same, but only while no window covers the pond there. Whatever a click would reach moves a little.
    var hover: (x: Double, y: Double)?
    private var lastHover: (x: Double, y: Double)?
    /// The pointer pushes a small wave over the water.
    private var ripple = (x: 0.0, strength: 0.0)

    private(set) var tones: Tones
    private(set) var time = 0.0
    private var canvas: Canvas
    private var sky: Sky
    private var nature: Nature
    private var frog: Frog
    private var ball: Ball?
    private(set) var isFrozen = false
    private var snowman: Snowman?
    /// Where the info line ends. A snowman left of it would stand behind the text.
    var infoEnd = 0.0
    /// Until then the ducks come to look at the snowman.
    private var admireUntil = 0.0
    private var particles: [Particle] = []
    private var crumbs: [Crumb] = []
    /// Counts down from 1 after a click on the sun.
    private var rays = 0.0
    private let leftEdge: Double
    /// A click below it falls into the pond, a click above it stirs the air.
    private let horizon: Double
    private let mountains: Mountains
    private var fog: Fog
    private let frontWave: Wave
    private let deepWaves: [Wave]

    init(width: Int, height: Int, leftEdge: Int) {
        self.width = width
        self.height = height
        self.leftEdge = Double(leftEdge)
        canvas = Canvas(width: width, height: height)
        let h = Double(height)
        frontWave = Wave(level: h * 0.85, height: 1.6, length: 24, speed: 0.45)
        deepWaves = [
            Wave(level: h * 0.888, height: 1.2, length: 31, speed: 0.2),
            Wave(level: h * 0.933, height: 1.2, length: 37, speed: -0.15),
        ]
        horizon = h * 0.62
        mountains = Mountains(width: width, foot: h * 0.79, highest: h * 0.39)
        fog = Fog(width: width, top: h * 0.52, bottom: h * 0.79)
        sky = Sky(width: width, height: height, horizon: horizon)
        nature = Nature(width: width, height: height, waterLevel: frontWave.level, leftEdge: leftEdge)
        frog = Frog(pad: nature.padCount - 3)
        tones = Tones(light: light, cloudiness: 0, tint: 1)
    }

    private func surface(_ wave: Wave, _ x: Double) -> Double {
        guard !isFrozen else { return wave.level.rounded(.down) }
        return wave.level + wave.height * (sin(x / wave.length + time * wave.speed) + 0.5 * sin(x / (wave.length * 0.43) - time * wave.speed * 1.7))
    }

    /// The edge of the water, or of the ice on the frozen pond.
    func waterline(_ x: Double) -> Double {
        let level = surface(frontWave, x), distance = abs(x - ripple.x)
        guard !isFrozen, ripple.strength > 0, distance < 40 else { return level }
        return level + 2.6 * ripple.strength * (1 - distance / 40) * cos(distance / 5 - time * 7)
    }

    private func duck(atX x: Double, y: Double) -> Duck? { ducks.last { $0.contains(x, y, waterline: waterline($0.x)) } }

    private func isLight(atX x: Double, y: Double) -> Bool {
        hypot(x - Double(lightCenter.x), y - Double(lightCenter.y)) < Double(SkyLight.radius + 2) && y < mountains.top(atX: x)
    }

    /// Whether a click here starts a snowman: on the ice, where nothing else is.
    private func isFreeSnow(atX x: Double, y: Double) -> Bool {
        let level = waterline(x)
        guard isFrozen, snowman == nil, y > level - 8, y <= level + 5, x > infoEnd, range.contains(x) else { return false }
        return duck(atX: x, y: y) == nil && ball?.contains(x, y) != true && !frog.contains(x, y) && nature.pad(atX: x, y: y, waterline: waterline) == nil
    }

    private var range: ClosedRange<Double> { leftEdge + 12...Double(width) - 12 }
    private var lightCenter: (x: Int, y: Int) { light.center(width: width, height: height, leftEdge: leftEdge, mountains: mountains) }

    // MARK: Conditions

    func setWeather(falling: Sky.Falling, clouds: Int) {
        sky.falling = falling
        sky.cloudCount = min(clouds, Sky.maxClouds)
        mixTones()
    }

    /// The snowman melts with the ice.
    func setFrozen(_ isCold: Bool) {
        isFrozen = isCold
        if !isCold { snowman = nil }
    }

    private func mixTones() {
        tones = Tones(light: light, cloudiness: Double(sky.cloudCount) / Double(Sky.maxClouds), tint: tint)
    }

    func setBall(_ isThere: Bool) {
        if isThere, ball == nil { ball = Ball(x: Double(width) * 0.6) } else if !isThere { ball = nil }
    }

    func fillPond(with cares: [DuckCare]) {
        ducks = cares.enumerated().map { index, care in
            Duck(kind: DuckKind.flock[index % DuckKind.flock.count], care: care, x: .random(in: Double(width) * 0.35...Double(width) * 0.75))
        }
    }

    // MARK: Play

    /// Everything in the pond answers to a click in its own way. A click on the open pond throws a piece of bread.
    func click(x: Double, y: Double) {
        let water = waterline(x), spots = nature.frogSpots(waterline: waterline)
        if let duck = duck(atX: x, y: y) {
            duck.pet(at: time)
        } else if ball?.contains(x, y) == true {
            kickBall(fromX: x)
        } else if snowman?.contains(x, y, level: water) == true || isFreeSnow(atX: x, y: y) {
            buildSnowman(atX: x)
        } else if frog.contains(x, y) {
            let next = spots.indices.filter { $0 != frog.pad }.min { abs(spots[$0].x - frog.x) < abs(spots[$1].x - frog.x) }
            if let next { leap(to: next, spots: spots) }
        } else if let pad = nature.pad(atX: x, y: y, waterline: waterline) {
            leap(to: pad, spots: spots)
        } else if nature.rustle(atX: x, y: y, waterline: waterline) {
            if isFrozen { splash(x: x, y: y, count: 10) } else { releaseInsects(x: x, y: y) }
        } else if isLight(atX: x, y: y) {
            if light.isDay { rays = 1 } else { shootStar() }
        } else if let cloud = sky.cloud(atX: x, y: y) {
            shower(from: cloud)
        } else if y > water + 5 {
            add(Particle.bubbles(x: x, y: y, count: 7, color: tones.crest))
            nature.scareFish(fromX: x)
        } else if y > horizon {
            dropCrumb(x: x, y: y)
        } else {
            blowWind(x: x, y: y)
        }
    }

    func feedAll() {
        for duck in ducks { dropCrumb(x: duck.x + .random(in: -14...14), y: waterline(duck.x) - 40) }
    }

    func kickBall(fromX x: Double? = nil) {
        ball?.kick(fromX: x ?? (Bool.random() ? 0 : Double(width)), time: time, target: snowman.flatMap { $0.isComplete ? top(of: $0) : nil })
        ducks.forEach { $0.startle(at: time) }
    }

    /// Starts a snowman here, or adds the next ball of snow to the one that stands. The ducks come to look at a complete one.
    private func buildSnowman(atX x: Double) {
        if snowman == nil { snowman = Snowman(x: x) } else { snowman?.grow() }
        guard let snowman else { return }
        splash(x: snowman.x, y: top(of: snowman).y, count: 9)
        guard snowman.isComplete else { return }
        admireUntil = time + 20
        ducks.forEach { $0.startle(at: time) }
    }

    private func top(of snowman: Snowman) -> (x: Double, y: Double) { (snowman.x, waterline(snowman.x) - snowman.top) }

    /// Something small happens by itself, for the screen saver, where nobody can click.
    func surprise() {
        switch Int.random(in: 0..<(isFrozen ? 7 : 5)) {
        case 5, 6:
            let x = Double.random(in: range)
            if snowman != nil || x > infoEnd { buildSnowman(atX: x) }
        case 0: feedAll()
        case 1: kickBall()
        case 2: click(x: Double(lightCenter.x), y: Double(lightCenter.y))
        case 3: click(x: .random(in: leftEdge...Double(width)), y: Double(height) * 0.95)
        default: blowWind(x: .random(in: leftEdge...Double(width)), y: horizon * .random(in: 0.1...0.8))
        }
    }

    func wakeAll() { ducks.forEach { $0.startle(at: time) } }

    func sleepAll() {
        crumbs = []
        particles = []
        rays = 0
        ducks.forEach { $0.sleep(until: time + 30) }
    }

    private func dropCrumb(x: Double, y: Double) {
        guard !ducks.isEmpty, crumbs.count < Self.maxCrumbs else { return }
        let x = min(max(x, range.lowerBound), range.upperBound)
        crumbs.append(Crumb(x: x, y: min(y, waterline(x) - 1)))
        ducks.forEach { $0.startle(at: time) }
    }

    private func leap(to pad: Int, spots: [(x: Double, y: Double)]) {
        guard frog.isResting, pad != frog.pad else { return }
        splash(x: frog.x, y: frog.y, count: 4)
        frog.leap(to: pad, spots: spots, isFrozen: isFrozen)
    }

    private func releaseInsects(x: Double, y: Double) {
        let isBright = tones.isLight
        add(
            (0..<4).map { _ in
                Particle(
                    kind: .insect, x: x + .random(in: -8...8), y: y - .random(in: 0...12), vx: .random(in: -10...10), vy: .random(in: -9 ... -3),
                    life: .random(in: 6...11), color: isBright ? tones.insect : Palette.amber, width: isBright ? 2 : 1, blinks: !isBright)
            })
    }

    private func shootStar() {
        let x = Double.random(in: leftEdge + 20...Double(width) * 0.7), y = Double.random(in: 6...max(8, horizon * 0.4))
        add(
            (0..<9).map { i in
                Particle(
                    kind: .streak, x: x - Double(i) * 3, y: y - Double(i), vx: 120, vy: 40, life: 1.1, color: mix(rgb(0xC9C9CC), tones.sky, Double(i) / 9),
                    width: 3)
            })
    }

    private func shower(from cloud: (x: Double, y: Double, width: Double)) {
        let isCold = sky.falling == .snow || isFrozen && sky.falling == .nothing
        add(
            (0..<24).map { _ in
                Particle(
                    kind: .drop, x: cloud.x + .random(in: -0.45...0.45) * cloud.width, y: cloud.y + 3 + .random(in: 0...26), vx: 0, vy: isCold ? 4 : 30,
                    life: 5, color: isCold ? tones.snow.near : tones.rain.near, height: isCold ? 1 : 3)
            })
    }

    private func blowWind(x: Double, y: Double) {
        let side = x < Double(width) / 2 ? 1.0 : -1.0
        sky.blow(side * 34)
        add(
            (0..<5).map { i in
                Particle(
                    kind: .streak, x: x + .random(in: -20...20), y: y + Double(i - 2) * 5, vx: side * .random(in: 50...80), vy: 0, life: .random(in: 0.5...1.1),
                    color: tones.cloud, width: .random(in: 8...18))
            })
    }

    /// Drops of water, or bits of snow on the frozen pond.
    private func splash(x: Double, y: Double, count: Int) {
        add(Particle.splash(x: x, y: y, count: count, color: isFrozen ? tones.snow.near : tones.crest))
    }

    private func add(_ new: [Particle]) { particles += new.prefix(Self.maxParticles - particles.count) }

    // MARK: Motion

    func step(_ dt: Double) {
        time += dt
        rays = max(0, rays - dt / 2.5)
        sky.step(dt, time: time, waterline: waterline)
        fog.step(dt, wind: sky.wind)
        stepHover(dt)
        nature.step(dt, visitor: hover.flatMap { $0.y > waterline($0.x) + 5 ? $0 : nil })
        for i in particles.indices {
            // Bubbles end at the lower side of the ice.
            let ice = isFrozen && particles[i].kind == .bubble ? Double(Ice.thickness) : 0
            particles[i].step(dt, floor: waterline(particles[i].x) + ice)
        }
        particles.removeAll { $0.life <= 0 }
        if let wet = frog.step(dt, time: time, spots: nature.frogSpots(waterline: waterline), isFrozen: isFrozen) { splash(x: wet.x, y: wet.y - 5, count: 8) }
        stepBall(dt)
        snowman?.step(dt, level: waterline(0), range: range)
        stepCrumbs(dt)
        stepDucks(dt)
    }

    /// Lets this much time pass at once, for pictures.
    func run(seconds: Double) { for _ in 0..<Int(seconds * Self.framesPerSecond) { step(1 / Self.framesPerSecond) } }

    private func stepBall(_ dt: Double) {
        guard let x = ball?.x else { return }
        // In the water it sinks in a little, on the ice it does not.
        if ball?.step(dt, water: waterline(x) - (isFrozen ? 1 : 0), range: range) == true { splash(x: x, y: waterline(x), count: 6) }
        guard let snowman, snowman.isComplete, let ball, case let head = top(of: snowman), ball.hits(head, from: x) else { return }
        self.ball?.bounceOff()
        self.snowman?.loseHead(toRight: ball.x > x, level: waterline(head.x))
        admireUntil = 0
        splash(x: head.x, y: head.y, count: 16)
        for duck in ducks where abs(duck.x - head.x) < 45 { duck.tumble(until: time + 1.4) }
    }

    /// The ducks stand in a row on both sides of the snowman, the nearest one first.
    private func sight(for duck: Duck) -> (place: Double, x: Double)? {
        guard let snowman, snowman.isComplete, admireUntil > time else { return nil }
        let isLeft = duck.x < snowman.x
        let row = ducks.filter { ($0.x < snowman.x) == isLeft }.sorted { abs($0.x - snowman.x) < abs($1.x - snowman.x) }
        let place = snowman.x + (isLeft ? -1 : 1) * Double(24 + 17 * (row.firstIndex { $0 === duck } ?? 0))
        return (min(max(place, range.lowerBound), range.upperBound), snowman.x)
    }

    private func stepHover(_ dt: Double) {
        ripple.strength = max(0, ripple.strength - dt / 1.6)
        if let hover, let lastHover, case let speed = abs(hover.x - lastHover.x) / dt, speed > 8, abs(hover.y - surface(frontWave, hover.x)) < 9 {
            ripple = (hover.x, max(ripple.strength, min(1, 0.3 + speed / 240)))
        }
        lastHover = hover
        if let hover, abs(hover.x - frog.x) < 45, abs(hover.y - frog.y) < 45 { frog.look(toX: hover.x) }
    }

    private func stepCrumbs(_ dt: Double) {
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
    }

    private func stepDucks(_ dt: Double) {
        var free = crumbs
        let toy = ball.flatMap { $0.playUntil > time ? $0.x : nil }
        for duck in ducks {
            let nearest = free.min { abs($0.x - duck.x) < abs($1.x - duck.x) }
            if duck.mode != .sleeping, let nearest { free.removeAll { $0 === nearest } }
            let others = ducks.filter { $0 !== duck }.map(\.x)
            let event = duck.step(
                dt, time: time, range: range, others: others, crumb: nearest, toy: toy, sight: sight(for: duck), pointer: pointer, isNight: isNight)
            switch event {
            case .ate(let crumb): crumbs.removeAll { $0 === crumb }
            case .reachedToy: if ball?.isMovable == true { ball?.nudge(toRight: duck.facesRight) }
            case nil: break
            }
        }
    }

    // MARK: Drawing

    func render() -> Canvas {
        canvas.clear(tones.sky)
        sky.drawStars(on: &canvas, tones: tones, time: time)
        let target = hover.flatMap { duck(atX: $0.x, y: $0.y) }, bounce = Int(time * 4) % 2
        let isLightHovered = hover.map { isLight(atX: $0.x, y: $0.y) } ?? false
        light.draw(on: &canvas, at: lightCenter, tones: tones, rays: rays, isHovered: isLightHovered)
        sky.drawClouds(on: &canvas, tones: tones, hover: isLightHovered ? nil : hover)
        mountains.draw(on: &canvas, tones: tones, isWinter: isFrozen)
        fog.draw(on: &canvas, tones: tones)
        sky.drawFalling(on: &canvas, tones: tones)
        nature.drawReeds(on: &canvas, tones: tones, waterline: waterline, time: time, wind: sky.wind, hover: hover, isFrozen: isFrozen)
        let isBallHovered = target == nil && hover.map { ball?.contains($0.x, $0.y) == true } ?? false
        if let snowman {
            let isHovered = target == nil && !isBallHovered && hover.map { snowman.contains($0.x, $0.y, level: waterline($0.x)) } ?? false
            snowman.draw(on: &canvas, level: Int(waterline(snowman.x)), lift: isHovered ? bounce : 0, tones: tones)
        } else if let hover, isFreeSnow(atX: hover.x, y: hover.y) {
            Ice.drawHeap(on: &canvas, x: Int(hover.x), level: Int(waterline(hover.x)), tones: tones)
        }
        for duck in ducks {
            let lift = duck === target && duck.mode != .sleeping && !duck.care.isGrumpy ? bounce : 0
            duck.draw(
                on: &canvas, waterline: Int(waterline(duck.x)) - lift, time: time, tones: tones, isOnIce: isFrozen, isSnowedOn: sky.falling == .snow)
        }
        ball?.draw(on: &canvas, lift: isBallHovered ? bounce : 0, tones: tones)
        let crest = drawWave(waterline, tones.water)
        for (wave, color) in zip(deepWaves, tones.deepWater) { drawWave({ surface(wave, $0) }, color) }
        nature.drawUnderWater(on: &canvas, tones: tones, time: time)
        if isFrozen {
            Ice.draw(on: &canvas, level: crest[0], tones: tones)
        } else {
            for (x, y) in crest.enumerated() where !isBehindAnimal(x) { canvas.fill(x, y, 1, 1, tones.crest) }
        }
        nature.drawPads(on: &canvas, tones: tones, waterline: waterline)
        frog.draw(on: &canvas, time: time, isWinter: isFrozen)
        for crumb in crumbs { canvas.fill(Int(crumb.x), Int(crumb.y) - 1, 2, 2, rgb(0xC9A26A)) }
        for particle in particles { particle.draw(on: &canvas) }
        return canvas
    }

    /// Fills whole rows below the lowest point of the wave, which is much faster than column by column.
    @discardableResult
    private func drawWave(_ line: (Double) -> Double, _ color: Pixel) -> [Int] {
        let tops = (0..<width).map { Int(line(Double($0))) }
        let lowest = tops.max() ?? height
        for (x, top) in tops.enumerated() { canvas.fill(x, top, 1, lowest - top, color) }
        canvas.fill(0, lowest, width, height - lowest, color)
        return tops
    }

    /// The bright crest would cut through a swimming duck and the ball.
    private func isBehindAnimal(_ x: Int) -> Bool {
        if let ball, abs(Double(x) - ball.x) < 3 { return true }
        return ducks.contains { abs(Double(x) - $0.x) < ($0.kind.isSmall ? 4 : 6) }
    }
}
