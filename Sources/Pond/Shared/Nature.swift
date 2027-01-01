import Foundation

/// Everything that grows in the pond, and its fish. A screen of the same size always gets the same pond.
struct Nature {
    private struct Stem {
        let x: Int, height: Int, lean: Double, color: Pixel, hasHead: Bool
    }

    private struct Plant {
        let x: Int, height: Int, color: Pixel
    }

    private struct Fish {
        var x: Double
        let y: Double, speed: Double
        var facesRight: Bool
        /// Above 0 while it flees from a click.
        var fright = 0.0
    }

    private struct Pad {
        let x: Int, width: Int
        var flower: Pixel?
    }

    private struct Stone {
        let x: Int, width: Int, height: Int
    }

    /// Snow between the reeds of the frozen pond.
    private struct Drift {
        let x: Int, half: Int, height: Double
    }

    private let width: Int
    private let height: Int
    private let floor: [Int]
    private let pads: [Pad]
    private let stones: [Stone]
    private let drifts: [Drift]
    private var stems: [Stem] = []
    private var plants: [Plant] = []
    private var fish: [Fish] = []
    private var rustle = (x: 0.0, strength: 0.0)

    init(width: Int, height: Int, waterLevel: Double, leftEdge: Int) {
        self.width = width
        self.height = height
        floor = (0..<width).map { height - 9 + Int((3 * sin(Double($0) / 47) + 1.4 * sin(Double($0) / 13)).rounded()) }
        func at(_ share: Double, _ offset: Int = 0) -> Int { Int(Double(width) * share) + offset }
        pads = [
            Pad(x: at(0.22), width: 15), Pad(x: at(0.22, 18), width: 11), Pad(x: at(0.42), width: 13, flower: rgb(0xB98A94)),
            Pad(x: at(0.75), width: 17, flower: rgb(0xC6C6CA)), Pad(x: at(0.75, 22), width: 12), Pad(x: at(0.75, 39), width: 9),
        ]
        stones = [
            Stone(x: at(0.11), width: 22, height: 9), Stone(x: at(0.11, 23), width: 12, height: 5), Stone(x: at(0.46), width: 16, height: 7),
            Stone(x: at(0.7), width: 26, height: 10), Stone(x: at(0.7, 26), width: 12, height: 6), Stone(x: at(0.93), width: 20, height: 8),
        ]

        // Small screens get smaller and fewer plants, but not in full proportion.
        var random = SeededRandom(state: 4)
        let size = min(1, 0.4 + 0.6 * Double(width) / 853), depth = Double(height) - waterLevel
        drifts = [
            Drift(x: at(0.87), half: Int(46 * size), height: 6), Drift(x: at(0.965), half: Int(40 * size), height: 8),
            Drift(x: leftEdge + 12, half: 24, height: 5),
        ]
        grow(at: at(0.86), spread: 26 * size, count: Int(15 * size), tallest: Int(62 * size), &random)
        grow(at: at(0.95), spread: 18 * size, count: Int(9 * size), tallest: Int(44 * size), &random)
        grow(at: leftEdge + 7, spread: 4, count: 3, tallest: 22, &random)
        for i in 0..<width / 18 {
            let center = [0.18, 0.55, 0.82][i % 3] * Double(width)
            plants.append(
                Plant(
                    x: Int(center + random.spread(Double(width) * 0.06)), height: Int(depth * .random(in: 0.12...0.47, using: &random)),
                    color: [rgb(0x21342C), rgb(0x263C31), rgb(0x1D2E29)].randomElement(using: &random)!))
        }
        for _ in 0..<max(2, width / 170) {
            fish.append(
                Fish(
                    x: .random(in: Double(leftEdge)...Double(width), using: &random), y: waterLevel + depth * .random(in: 0.36...0.66, using: &random),
                    speed: .random(in: 1.5...3.5, using: &random), facesRight: .random(using: &random)))
        }
    }

    private mutating func grow(at center: Int, spread: Double, count: Int, tallest: Int, _ random: inout SeededRandom) {
        for _ in 0..<count * 2 {
            stems.append(
                Stem(
                    x: center + Int(random.spread(spread)), height: .random(in: tallest / 3...tallest * 4 / 5, using: &random),
                    lean: .random(in: -9...9, using: &random), color: [rgb(0x25302A), rgb(0x2A372D), rgb(0x222B26)].randomElement(using: &random)!, hasHead: false))
        }
        for _ in 0..<count {
            stems.append(
                Stem(
                    x: center + Int(random.spread(spread * 0.8)), height: .random(in: tallest * 3 / 5...tallest, using: &random),
                    lean: .random(in: -4...4, using: &random), color: rgb(0x334035), hasHead: true))
        }
    }

    // MARK: Play

    var padCount: Int { pads.count }

    /// Where the frog sits on each pad, beside the flower if there is one.
    func frogSpots(waterline: (Double) -> Double) -> [(x: Double, y: Double)] {
        pads.map { pad in
            let middle = Double(pad.x + pad.width / 2)
            return (middle - (pad.flower == nil ? 0 : 5), Double(Int(waterline(middle))) - 1)
        }
    }

    func pad(atX x: Double, y: Double, waterline: (Double) -> Double) -> Int? {
        pads.firstIndex { x > Double($0.x) - 1 && x < Double($0.x + $0.width) + 1 && abs(y - waterline(x)) < 6 }
    }

    /// Shakes the reeds at this point. Returns false if there are none.
    mutating func rustle(atX x: Double, y: Double, waterline: (Double) -> Double) -> Bool {
        let water = waterline(x)
        guard y < water, stems.contains(where: { abs(Double($0.x) - x) < 5 && y > water - Double($0.height) - 8 }) else { return false }
        rustle = (x, 1)
        return true
    }

    mutating func scareFish(fromX x: Double) {
        for i in fish.indices where abs(fish[i].x - x) < 160 {
            fish[i].facesRight = fish[i].x > x
            fish[i].fright = 1
        }
    }

    /// Fish are curious: they swim up to a `visitor`, the pointer under water, until a click scares them.
    mutating func step(_ dt: Double, visitor: (x: Double, y: Double)?) {
        rustle.strength = max(0, rustle.strength - dt / 2.5)
        for i in fish.indices {
            fish[i].fright = max(0, fish[i].fright - dt / 2.5)
            var speed = fish[i].speed + 48 * fish[i].fright
            if let visitor, fish[i].fright == 0, abs(visitor.x - fish[i].x) < 90 {
                let distance = visitor.x - fish[i].x
                if abs(distance) > 3 { fish[i].facesRight = distance > 0 }
                speed = abs(distance) > 12 ? 14 : 0
            }
            fish[i].x += (fish[i].facesRight ? 1 : -1) * speed * dt
            // They turn around outside the screen.
            if fish[i].x < -20 { fish[i].facesRight = true } else if fish[i].x > Double(width) + 20 { fish[i].facesRight = false }
        }
    }

    // MARK: Drawing

    /// Reeds, drawn before the water, which hides their feet. They bend away from the pointer, and carry snow on the frozen pond.
    func drawReeds(
        on canvas: inout Canvas, tones: Tones, waterline: (Double) -> Double, time: Double, wind: Double, hover: (x: Double, y: Double)?, isFrozen: Bool
    ) {
        let head = tones.lit(rgb(0x5C4633), gain: 0.4)
        for stem in stems {
            let base = Int(waterline(Double(stem.x))) + 3, color = tones.lit(stem.color)
            let shake = rustle.strength * max(0, 1 - abs(Double(stem.x) - rustle.x) / 40) * 6 * sin(time * 14 + Double(stem.x))
            var push = 0.0
            if let hover, hover.y < Double(base), hover.y > Double(base - stem.height - 12) {
                let distance = Double(stem.x) - hover.x
                push = max(0, 1 - abs(distance) / 16) * (distance < 0 ? -9 : 9)
            }
            let bend = stem.lean + 1.5 * sin(time * 0.5 + Double(stem.x) * 0.06) + wind * 0.3 + shake + push
            for i in 0..<stem.height {
                let share = Double(i) / Double(stem.height)
                canvas.fill(stem.x + Int((bend * share * share).rounded()), base - i, !stem.hasHead && share < 0.45 ? 2 : 1, 1, color)
            }
            guard stem.hasHead else { continue }
            let top = stem.x + Int(bend.rounded())
            canvas.fill(top, base - stem.height - 7, 1, 2, color)
            canvas.fill(top - 1, base - stem.height - 5, 3, 7, head)
            if isFrozen { canvas.fill(top - 1, base - stem.height - 6, 3, 2, tones.snow.near) }
        }
        guard isFrozen else { return }
        for drift in drifts {
            for x in drift.x - drift.half..<drift.x + drift.half {
                let share = Double(x - drift.x) / Double(drift.half)
                let rise = Int((drift.height * cos(share * .pi / 2) + 0.8 * sin(Double(x) / 3)).rounded())
                canvas.fill(x, Int(waterline(Double(x))) - rise, 1, rise, tones.snow.near)
            }
        }
    }

    /// Plants, stones and fish, drawn on top of the water.
    func drawUnderWater(on canvas: inout Canvas, tones: Tones, time: Double) {
        for plant in plants {
            let color = tones.lit(plant.color)
            for i in 0..<plant.height {
                let sway = 1.6 * sin(Double(i) / 4 + Double(plant.x) - time * 0.6)
                canvas.fill(plant.x + Int(sway.rounded()), height - 8 - i, i < plant.height / 2 ? 2 : 1, 1, color)
            }
        }
        let ground = tones.lit(rgb(0x272622), gain: 1.9), stoneTop = tones.lit(rgb(0x373A40)), stoneSide = tones.lit(rgb(0x2B2D32))
        for (x, top) in floor.enumerated() { canvas.fill(x, top, 1, height - top, ground) }
        for stone in stones {
            let bottom = floor[min(max(stone.x, 0), width - 1)] + 2
            for row in 0..<stone.height {
                let rise = Double(stone.height - row - 1) / Double(stone.height)
                let half = max(1, Int(Double(stone.width) / 2 * (1 - rise * rise).squareRoot()))
                canvas.fill(stone.x - half, bottom - stone.height + row, half * 2, 1, row == 0 ? stoneTop : stoneSide)
            }
        }
        let scales = tones.lit(rgb(0x3E4A56))
        for one in fish {
            let y = Int(one.y + 1.5 * sin(time * 0.4 + one.y))
            canvas.sprite(Self.fishSprite, x: Int(one.x), y: y, flipped: !one.facesRight, colors: ["#": scales, "k": rgb(0x141416)])
        }
    }

    /// Lily pads, drawn last because they float.
    func drawPads(on canvas: inout Canvas, tones: Tones, waterline: (Double) -> Double) {
        let rim = tones.lit(rgb(0x2F4434), gain: 0.6), leaf = tones.lit(rgb(0x39523E), gain: 0.6)
        for pad in pads {
            let y = Int(waterline(Double(pad.x + pad.width / 2)))
            canvas.fill(pad.x, y, pad.width, 1, rim)
            canvas.fill(pad.x + 1, y - 1, pad.width - 2, 1, leaf)
            guard let flower = pad.flower else { continue }
            canvas.sprite(Self.flowerSprite, x: pad.x + pad.width / 2 + 1, y: y - 4, colors: ["#": flower, "o": Palette.amber])
        }
    }

    private static let fishSprite = Sprite(["#...###...", "##.######.", ".#######k#", "##.######.", "#...###..."])
    private static let flowerSprite = Sprite(["..#..", ".###.", "##o##"])
}

/// SplitMix64, so that a pond looks the same after each start.
struct SeededRandom: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// Values close to 0 are the most likely, `width` is about one standard deviation.
    mutating func spread(_ width: Double) -> Double {
        var sum = 0.0
        for _ in 0..<3 { sum += .random(in: -1...1, using: &self) }
        return sum * width
    }
}
