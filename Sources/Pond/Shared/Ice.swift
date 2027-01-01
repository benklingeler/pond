import Foundation

/// The sheet of ice on the frozen pond, with a little snow on top.
enum Ice {
    /// How far the ice reaches down at its thickest place.
    static let thickness = 14

    static func draw(on canvas: inout Canvas, level: Int, tones: Tones) {
        for x in 0..<canvas.width {
            let depth = 9 + Int((1.6 * sin(Double(x) / 19) + 1.2 * sin(Double(x) / 7)).rounded())
            canvas.fill(x, level + 1, 1, depth - 1, tones.ice)
            canvas.fill(x, level + depth, 1, 2, tones.iceEdge)
            // Short slanted lines where the light falls in.
            let column = x % 53
            if column < 3 || column == 9 || column == 10 { canvas.fill(x, level + 7 - column % 9, 1, 1, tones.iceShine) }
        }
        canvas.fill(0, level, canvas.width, 1, tones.snow.near)
    }

    /// A little snow under the pointer, where a click starts a snowman.
    static func drawHeap(on canvas: inout Canvas, x: Int, level: Int, tones: Tones) {
        canvas.fill(x - 7, level - 1, 14, 1, tones.snow.near)
        canvas.fill(x - 4, level - 2, 8, 1, tones.snow.near)
    }
}
