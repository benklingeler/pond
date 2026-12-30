// Draws the pictures of the README and the brand, without a window and without anything of your desktop.
// scripts/media.sh builds and runs it.
//
//   demo brand <folder> <iconset>
//   demo stills <folder>
//   demo day <out.mp4>              needs ffmpeg
import AppKit

NSTimeZone.default = TimeZone(identifier: "Europe/Berlin")!

let arguments = CommandLine.arguments
switch arguments.dropFirst().first {
case "brand" where arguments.count == 4: Brand.write(to: arguments[2], iconset: arguments[3])
case "stills" where arguments.count == 3: Stills.write(to: arguments[2])
case "day" where arguments.count == 3: SpeedRun().film(to: arguments[2])
default:
    print("usage: demo brand <folder> <iconset> | stills <folder> | day <out.mp4>")
    exit(2)
}
