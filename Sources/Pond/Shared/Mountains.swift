import Foundation

/// Faint mountains behind the pond with their feet in the fog, where the sun and the moon rise and set.
/// A screen of the same size always gets the same mountains.
struct Mountains {
    private struct Peak {
        /// Where it stands and how far its slopes reach, as shares of the width.
        let x: Double, left: Double, right: Double
        /// 1 for the highest.
        let height: Double
    }

    /// The first three are in the order of the colors in `Tones.mountains`. `winterSnow` is sunny while the pond is open.
    private enum Part: Int { case sunny, shaded, snow, winterSnow }

    private struct Span {
        let x: Int, y: Int, width: Int, part: Part
    }

    /// From the front to the back.
    private static let peaks = [
        Peak(x: 0.2, left: 0.3, right: 0.26, height: 0.56), Peak(x: 0.53, left: 0.22, right: 0.34, height: 0.68),
        Peak(x: 0.36, left: 0.38, right: 0.36, height: 1), Peak(x: 0.95, left: 0.32, right: 0.3, height: 0.46),
    ]

    private var tops: [Int] = []
    private var spans: [Span] = []

    /// `foot` is the lowest row that shows, `highest` the height of the highest peak above it.
    init(width: Int, foot: Double, highest: Double) {
        var random = SeededRandom(state: 5)
        let rough = Self.noise(width, steps: [(61, 0.07), (23, 0.04), (9, 0.02), (4, 0.01)], &random)
        let edge = Self.noise(Int(foot) + 1, steps: [(31, highest * 0.08), (12, highest * 0.04), (4, highest * 0.02)], &random)

        let outlines = Self.peaks.map { peak in
            (0..<width).map { x in
                let share = Double(x) / Double(width)
                let distance = share < peak.x ? (peak.x - share) / peak.left : (share - peak.x) / peak.right
                // Slopes get steeper toward the top. The noise fades out at the foot.
                let height = peak.height * pow(max(0, 1 - distance), 1.35)
                return Int(foot - highest * (height + rough[x] * min(1, height * 3)))
            }
        }
        tops = (0..<width).map { x in outlines.map { $0[x] }.min()! }

        for y in (tops.min() ?? 0)..<Int(foot) {
            var start = 0, current: Part?
            for x in 0...width {
                var part: Part?
                if x < width, let front = outlines.firstIndex(where: { y >= $0[x] }) {
                    let peak = Self.peaks[front], summit = peak.x * Double(width), depth = Double(y) - (foot - highest * peak.height)
                    let isShaded = Double(x) > summit + depth * 0.22 + edge[y] * min(1, max(0, depth) / 20)
                    func isAbove(_ share: Double) -> Bool { Double(y) < foot - highest * share + edge[x % edge.count] * 0.7 }
                    part = isShaded ? .shaded : isAbove(0.78) ? .snow : isAbove(0.45) ? .winterSnow : .sunny
                }
                guard part != current else { continue }
                if let current { spans.append(Span(x: start, y: y, width: x - start, part: current)) }
                start = x
                current = part
            }
        }
    }

    /// The upper edge of the mountains, measured from the top of the screen.
    func top(atX x: Double) -> Double { Double(tops[min(max(Int(x), 0), tops.count - 1)]) }

    func draw(on canvas: inout Canvas, tones: Tones, isWinter: Bool) {
        for span in spans {
            let part = span.part == .winterSnow ? (isWinter ? .snow : .sunny) : span.part
            canvas.fill(span.x, span.y, span.width, 1, tones.mountains[part.rawValue])
        }
    }

    /// Random points every few pixels with straight lines between them, coarse and fine ones added up.
    private static func noise(_ count: Int, steps: [(length: Int, height: Double)], _ random: inout SeededRandom) -> [Double] {
        var sum = [Double](repeating: 0, count: count)
        for (length, height) in steps {
            let points = (0...count / length + 1).map { _ in Double.random(in: -height...height, using: &random) }
            for i in 0..<count {
                let share = Double(i % length) / Double(length)
                sum[i] += points[i / length] * (1 - share) + points[i / length + 1] * share
            }
        }
        return sum
    }
}
