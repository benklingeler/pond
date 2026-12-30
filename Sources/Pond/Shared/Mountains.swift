import Foundation

/// One faint group of mountains behind the pond and a low one far to the right, where the sun and the moon rise and set.
/// A screen of the same size always gets the same mountains.
struct Mountains {
    private struct Peak {
        /// Where it stands and how far its slopes reach, as shares of the width.
        let x: Double, left: Double, right: Double
        /// 1 for the highest.
        let height: Double
    }

    /// The order of the colors in `Tones.mountains`.
    private enum Part: Int { case sunny, shaded, snow, hill }

    private struct Span {
        let x: Int, y: Int, width: Int, part: Part
    }

    /// From the front to the back.
    private static let peaks = [
        Peak(x: 0.225, left: 0.17, right: 0.15, height: 0.6), Peak(x: 0.44, left: 0.13, right: 0.2, height: 0.7),
        Peak(x: 0.33, left: 0.2, right: 0.2, height: 1), Peak(x: 0.9, left: 0.2, right: 0.22, height: 0.4),
    ]

    private var tops: [Int] = []
    private var spans: [Span] = []

    init(width: Int, horizon: Double) {
        var random = SeededRandom(state: 5)
        let highest = horizon * 0.3, foot = Int(horizon) + 9
        let rough = Self.noise(width, steps: [(41, 0.09), (17, 0.055), (7, 0.03)], &random)
        let edge = Self.noise(foot + 1, steps: [(19, 7), (8, 4), (3, 2)], &random)
        let hills = Self.noise(width, steps: [(97, 5), (38, 2)], &random)

        let outlines = Self.peaks.map { peak in
            (0..<width).map { x in
                let share = Double(x) / Double(width)
                let distance = share < peak.x ? (peak.x - share) / peak.left : (share - peak.x) / peak.right
                // Slopes get steeper toward the top. The noise fades out at the foot.
                let height = peak.height * pow(max(0, 1 - distance), 1.35)
                return Int(horizon - highest * (height + rough[x] * min(1, height * 3)))
            }
        }
        tops = (0..<width).map { x in outlines.map { $0[x] }.min()! }
        let hillTops = hills.map { Int(horizon - 5 - abs($0)) }

        for y in (tops.min() ?? foot)..<foot {
            var start = 0, current: Part?
            for x in 0...width {
                var part: Part?
                if x < width, y >= hillTops[x] {
                    part = .hill
                } else if x < width, let front = outlines.firstIndex(where: { y >= $0[x] }) {
                    let peak = Self.peaks[front], summit = peak.x * Double(width), depth = Double(y) - (horizon - highest * peak.height)
                    let isShaded = Double(x) > summit + depth * 0.22 + edge[y] * min(1, max(0, depth) / 10)
                    let snowLine = horizon - highest * 0.72 + edge[x % edge.count] * 0.7
                    part = Double(y) < snowLine && !isShaded ? .snow : isShaded ? .shaded : .sunny
                }
                guard part != current else { continue }
                if let current { spans.append(Span(x: start, y: y, width: x - start, part: current)) }
                start = x
                current = part
            }
        }
        tops = zip(tops, hillTops).map(min)
    }

    /// The upper edge of the mountains, measured from the top of the screen.
    func top(atX x: Double) -> Double { Double(tops[min(max(Int(x), 0), tops.count - 1)]) }

    func draw(on canvas: inout Canvas, tones: Tones) {
        for span in spans { canvas.fill(span.x, span.y, span.width, 1, tones.mountains[span.part.rawValue]) }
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
