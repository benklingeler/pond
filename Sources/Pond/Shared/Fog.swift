import Foundation

/// Hides the feet of the mountains and lies over the far end of the pond. A few flat banks drift through it.
struct Fog {
    private struct Bank {
        var x: Double
        let y: Double, width: Double, height: Int, speed: Double
    }

    private let width: Int
    private let top: Double
    private let bottom: Double
    private var banks: [Bank]

    /// It starts to show at `top` and is closed from `bottom` on.
    init(width: Int, top: Double, bottom: Double) {
        self.width = width
        self.top = top
        self.bottom = bottom
        let w = Double(width), depth = bottom - top
        banks = [(0.08, 0.5, 0.5, 1.3), (0.5, 0.44, 0.38, -0.9), (0.88, 0.56, 0.44, 1.0), (0.34, 0.68, 0.6, 0.7), (0.7, 0.76, 0.5, -1.2)]
            .map { x, y, size, speed in Bank(x: x * w, y: top + y * depth, width: size * w, height: max(3, Int(depth * 0.07)), speed: speed) }
    }

    mutating func step(_ dt: Double, wind: Double) {
        for i in banks.indices {
            banks[i].x += (banks[i].speed + wind * 0.3) * dt
            let edge = banks[i].width / 2
            if banks[i].x > Double(width) + edge { banks[i].x = -edge } else if banks[i].x < -edge { banks[i].x = Double(width) + edge }
        }
    }

    func draw(on canvas: inout Canvas, tones: Tones) {
        for y in Int(top)..<Int(bottom) {
            let share = (Double(y) - top) / (bottom - top)
            canvas.blend(0, y, width, tones.fog, share * share * (3 - 2 * share))
        }
        canvas.fill(0, Int(bottom), width, canvas.height - Int(bottom), tones.fog)
        for bank in banks {
            for row in -bank.height...bank.height {
                let share = Double(row) / Double(bank.height + 1), half = Int(bank.width / 2 * (1 - share * share))
                canvas.blend(Int(bank.x) - half, Int(bank.y) + row, half * 2, tones.fogBank, 0.4)
            }
        }
    }
}
