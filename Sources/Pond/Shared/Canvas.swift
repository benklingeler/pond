import CoreGraphics
import Foundation

typealias Pixel = UInt32

func rgb(_ hex: UInt32) -> Pixel { 0xFF00_0000 | hex }

/// The colors that are the same by day and by night. The others are in `Tones`.
enum Palette {
    static let amber = rgb(0xD8A24A)
    static let red = rgb(0xC4605A)
    static let green = rgb(0x7DA871)
    static let blue = rgb(0x6F9FC0)
    static let ice = rgb(0x9CC0CC)
    static let violet = rgb(0x9A8AC4)
    static let cloud = rgb(0x8C8C92)
}

/// A small pixel buffer. The layer that shows it scales it up without smoothing.
struct Canvas {
    let width: Int
    let height: Int
    private var pixels: [Pixel]

    init(width: Int, height: Int) {
        self.width = width
        self.height = height
        pixels = Array(repeating: 0, count: width * height)
    }

    mutating func clear(_ color: Pixel) {
        set(0, pixels.count, color)
    }

    mutating func fill(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ color: Pixel) {
        let x0 = max(0, x), x1 = min(width, x + w), y0 = max(0, y), y1 = min(height, y + h)
        guard x0 < x1, y0 < y1 else { return }
        if x1 - x0 == width { return set(y0 * width, width * (y1 - y0), color) }
        for row in y0..<y1 { set(row * width + x0, x1 - x0, color) }
    }

    mutating func disc(_ x: Int, _ y: Int, radius: Int, _ color: Pixel) {
        for row in -radius...radius {
            let half = Int((pow(Double(radius) + 0.5, 2) - Double(row * row)).squareRoot())
            fill(x - half, y + row, half * 2 + 1, 1, color)
        }
    }

    private mutating func set(_ start: Int, _ count: Int, _ color: Pixel) {
        if count < 8 {
            for i in start..<start + count { pixels[i] = color }
        } else {
            var color = color
            pixels.withUnsafeMutableBufferPointer { memset_pattern4($0.baseAddress! + start, &color, count * MemoryLayout<Pixel>.stride) }
        }
    }

    /// Mixes a color into one row of pixels.
    mutating func blend(_ x: Int, _ y: Int, _ w: Int, _ color: Pixel, _ share: Double) {
        let x0 = max(0, x), x1 = min(width, x + w), share = Pixel(min(max(share, 0), 1) * 256)
        guard x0 < x1, y >= 0, y < height else { return }
        // Red and blue, and green alone, leave room between the channels for the multiplication.
        let redBlue = (color & 0xFF00FF) * share, green = (color >> 8 & 0xFF) * share, rest = 256 - share
        pixels.withUnsafeMutableBufferPointer { pixels in
            for i in y * width + x0..<y * width + x1 {
                let old = pixels[i]
                pixels[i] = 0xFF00_0000 | ((old & 0xFF00FF) &* rest &+ redBlue) >> 8 & 0xFF00FF | ((old >> 8 & 0xFF) &* rest &+ green) & 0xFF00
            }
        }
    }

    mutating func sprite(_ sprite: Sprite, x: Int, y: Int, flipped: Bool = false, colors: [Character: Pixel]) {
        for dot in sprite.dots {
            guard let color = colors[dot.key] else { continue }
            fill(x + (flipped ? sprite.width - 1 - dot.x : dot.x), y + dot.y, 1, 1, color)
        }
    }

    mutating func icon(_ icon: Icon, x: Int, y: Int, color: Pixel) {
        for (row, bits) in icon.rows.enumerated() where bits != 0 {
            for column in 0..<Icon.size where bits >> (Icon.size - 1 - column) & 1 == 1 {
                fill(x + column, y + row, 1, 1, color)
            }
        }
    }

    mutating func text(_ string: String, x: Int, y: Int, font: PixelFont = .small, color: Pixel) {
        var x = x
        for character in string {
            let glyph = font.glyph(character)
            for (row, bits) in glyph.rows.enumerated() {
                for column in 0..<glyph.width where bits >> (glyph.width - 1 - column) & 1 == 1 {
                    fill(x + column, y + row, 1, 1, color)
                }
            }
            x += glyph.width + font.spacing
        }
    }

    /// In the color space of its screen a picture needs no conversion, which would cost more than drawing it.
    func image(space: CGColorSpace? = nil, isOpaque: Bool = false) -> CGImage? {
        let alpha: CGImageAlphaInfo = isOpaque ? .noneSkipFirst : .premultipliedFirst
        let data = pixels.withUnsafeBytes { Data($0) }
        guard let provider = CGDataProvider(data: data as CFData) else { return nil }
        return CGImage(
            width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
            space: space ?? CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGBitmapInfo(rawValue: alpha.rawValue | CGBitmapInfo.byteOrder32Little.rawValue),
            provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }
}

/// Pixel art written as text, one character per pixel, a dot for nothing.
struct Sprite {
    let width: Int
    let height: Int
    let dots: [(x: Int, y: Int, key: Character)]

    init(_ rows: [String]) {
        width = rows.map(\.count).max() ?? 0
        height = rows.count
        dots = rows.enumerated().flatMap { y, row in
            row.enumerated().compactMap { x, key in key == "." ? nil : (x, y, key) }
        }
    }
}

/// Text is never scaled, so its pixels are as large as those of the pond.
struct PixelFont {
    typealias Glyph = (width: Int, rows: [Int])

    let height: Int
    let spacing: Int
    private let glyphs: [Character: Glyph]

    func width(_ string: String) -> Int { string.reduce(-spacing) { $0 + glyph($1).width + spacing } }

    func glyph(_ character: Character) -> Glyph { glyphs[character] ?? (3, []) }

    /// The digits of the clock, 16 rows each, written as one letter per row.
    static let large: PixelFont = {
        let rows: [Character: Int] = [
            "a": 0b001111100, "b": 0b011111110, "c": 0b110000011, "d": 0b000000011, "e": 0b110000000, "f": 0b111111111,
            "g": 0b001111110, "j": 0b001111000, "k": 0b000011000, "m": 0b000000110, "n": 0b000001100, "o": 0b000110000,
            "p": 0b001100000, "q": 0b011000000, "r": 0b011111111, "s": 0b001111111, "t": 0b111111110, "u": 0b111111100,
        ]
        let digits: [Character: String] = [
            "0": "abccccccccccccba", "1": "kjjkkkkkkkkkkkgg", "2": "abcddddmnkopqeff", "3": "abcdddggdddddcba",
            "4": "cccccccffddddddd", "5": "ffeeeeutdddddcba", "6": "abceeeutccccccba", "7": "ffdddmmnnkkkkkkk",
            "8": "abccccbbccccccba", "9": "abccccccrsdddcba",
        ]
        var glyphs = digits.mapValues { digit in (width: 9, rows: digit.map { rows[$0] ?? 0 }) }
        glyphs[":"] = (2, [0, 0, 0, 0, 3, 3, 0, 0, 0, 0, 3, 3])
        return PixelFont(height: 16, spacing: 2, glyphs: glyphs)
    }()

    static let small = PixelFont(height: 5, spacing: 1, glyphs: smallGlyphs)

    private static let smallGlyphs: [Character: Glyph] = {
        let narrow: [Character: String] = [
            "0": "75557", "1": "26227", "2": "71747", "3": "71717", "4": "55711", "5": "74717", "6": "74757",
            "7": "71111", "8": "75757", "9": "75717", "A": "25755", "B": "65656", "C": "34443", "D": "65556",
            "E": "74647", "F": "74644", "G": "34553", "H": "55755", "I": "72227", "J": "11152", "K": "55655",
            "L": "44447", "O": "25552", "P": "65644", "R": "65655", "S": "34216", "T": "72222", "U": "55557",
            "V": "55552", "X": "55255", "Y": "55222", "Z": "71247", "°": "25200", "-": "00700", "%": "51245",
        ]
        var all = narrow.mapValues { (width: 3, rows: $0.compactMap(\.wholeNumberValue)) }
        all[":"] = (1, [0, 1, 0, 1, 0])
        all["M"] = (5, [17, 27, 21, 17, 17])
        all["N"] = (4, [9, 13, 11, 9, 9])
        all["W"] = (5, [17, 17, 21, 21, 10])
        return all
    }()
}
