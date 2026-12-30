// Checks the two pictures that the app has drawn, then loads the screen saver as macOS does and lets it draw.
// Run through scripts/test.sh.
import AppKit
import ScreenSaver

func fail(_ reason: String) -> Never {
    print("smoke test failed: \(reason)")
    exit(1)
}

func skyBrightness(_ path: String) -> CGFloat {
    guard let data = try? Data(contentsOf: URL(fileURLWithPath: path)), let picture = NSBitmapImageRep(data: data) else { fail("no picture at \(path)") }
    guard picture.pixelsWide > 1400, picture.pixelsHigh > 900 else { fail("\(path) is too small") }
    return picture.colorAt(x: 4, y: 4)?.usingColorSpace(.sRGB)?.brightnessComponent ?? 0
}

let arguments = CommandLine.arguments
guard arguments.count == 4 else { fail("usage: smoke <day.png> <night.png> <Pond.saver>") }
let day = skyBrightness(arguments[1]), night = skyBrightness(arguments[2])
guard day > 0.5, night < 0.2 else { fail("the sky has a brightness of \(day) by day and \(night) at night") }

guard let bundle = Bundle(path: arguments[3]), bundle.load(), let type = bundle.principalClass as? ScreenSaverView.Type else {
    fail("the screen saver does not load")
}
guard let saver = type.init(frame: NSRect(x: 0, y: 0, width: 1470, height: 956), isPreview: false) else { fail("the screen saver has no view") }
saver.startAnimation()
RunLoop.main.run(until: .now + 1)
let hasPicture = saver.subviews.first?.layer?.sublayers?.contains { $0.contents != nil } ?? false
saver.stopAnimation()
guard hasPicture else { fail("the screen saver draws nothing") }
print("smoke test ok: the app draws day and night, the screen saver loads and draws")
