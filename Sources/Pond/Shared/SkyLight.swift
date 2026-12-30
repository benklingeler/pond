import Foundation

/// Where the sun or the moon stands. The sun crosses the sky from sunrise to sunset, the moon from sunset to sunrise.
struct SkyLight {
    let isDay: Bool
    /// 0 when it rises on the left, 1 when it sets on the right.
    let progress: Double
    /// Seconds to the closest sunrise or sunset, negative at night.
    private let distance: Double

    init(isDay: Bool, progress: Double, distance: Double? = nil) {
        self.isDay = isDay
        self.progress = progress
        self.distance = distance ?? (isDay ? 10800 : -10800)
    }

    /// Calculated from the date and the position of the town, to within a few minutes. Without a town, the time zone
    /// gives a rough one.
    init(at date: Date, town: Town?) {
        let day = 86400.0, radians = Double.pi / 180
        let latitude = town?.latitude ?? 45, longitude = town?.longitude ?? Double(TimeZone.current.secondsFromGMT(for: date)) / 240
        let dayOfYear = Double(Calendar.current.ordinality(of: .day, in: .year, for: date) ?? 1)

        let angle = 2 * Double.pi * (dayOfYear - 81) / 364
        let sundialLead = 60 * (9.87 * sin(2 * angle) - 7.53 * cos(angle) - 1.5 * sin(angle))
        let declination = 23.45 * radians * sin(2 * Double.pi * (284 + dayOfYear) / 365)
        let cosine = (sin(-0.833 * radians) - sin(latitude * radians) * sin(declination)) / (cos(latitude * radians) * cos(declination))
        // Near the poles the sun may not rise or set at all, then one of the two gets only a moment.
        let halfDay = acos(min(max(cosine, -0.999), 0.999)) / radians * 240

        // Seconds since midnight on a sundial, where the sun is highest at noon.
        let sundial = (date.timeIntervalSince1970 + longitude * 240 + sundialLead + day).truncatingRemainder(dividingBy: day)
        let sinceSunrise = sundial - (day / 2 - halfDay), sinceSunset = sundial - (day / 2 + halfDay)
        let isDay = sinceSunrise >= 0 && sinceSunset < 0
        let length = isDay ? 2 * halfDay : day - 2 * halfDay
        let passed = isDay ? sinceSunrise : sinceSunset < 0 ? sinceSunset + day : sinceSunset
        self.init(isDay: isDay, progress: passed / length, distance: min(passed, length - passed) * (isDay ? 1 : -1))
    }

    /// 0 at night, 1 by day. It changes from 40 minutes before sunrise to an hour after it, and back around sunset.
    var daylight: Double {
        let share = min(max((distance + 2400) / 6000, 0), 1)
        return share * share * (3 - 2 * share)
    }

    /// Changes twice a day, half an hour after sunrise and before sunset, when dark text becomes easier to read.
    var isLight: Bool { daylight > Self.lightFrom }
    static let lightFrom = 0.75

    /// The red of dawn and dusk, 1 at its strongest.
    var glow: Double { max(0, 1 - abs(distance - 300) / 3900) }

    static let radius = 17

    /// It rises and sets behind the mountains: at sunrise and sunset its upper edge just touches them.
    func center(width: Int, height: Int, leftEdge: Double, mountains: Mountains) -> (x: Int, y: Int) {
        let margin = Double(Self.radius + 14), left = leftEdge + margin, right = Double(width) - margin
        let ridge = mountains.top(atX: left) * (1 - progress) + mountains.top(atX: right) * progress
        let low = ridge + Double(Self.radius), high = Double(height) * 0.17
        return (Int(left + (right - left) * progress), Int(low - (low - high) * sin(.pi * progress)))
    }

    /// `rays` goes from 0 to 1 and draws short beams around the sun. Under the pointer the sun and the moon grow a little.
    func draw(on canvas: inout Canvas, at center: (x: Int, y: Int), tones: Tones, rays: Double, isHovered: Bool) {
        let (x, y) = center, growth = isHovered ? 2 : 0
        let color = isDay ? tones.sun : isHovered ? mix(tones.moon, rgb(0xFFFFFF), 0.1) : tones.moon
        func disc(_ radius: Int, _ color: Pixel) {
            for row in -radius...radius {
                let half = Int((pow(Double(radius) + 0.5, 2) - Double(row * row)).squareRoot())
                canvas.fill(x - half, y + row, half * 2 + 1, 1, color)
            }
        }
        if isDay { for (radius, ring) in zip([104, 68, 38], tones.halo) { disc(radius, ring) } }
        disc(Self.radius + growth, color)
        if isDay {
            guard rays > 0 else { return }
            let length = Int(7 * sin(.pi * rays)) + 1
            for beam in 0..<12 {
                let angle = Double(beam) * .pi / 6
                for step in 0..<length {
                    let distance = Double(Self.radius + 5 + step)
                    canvas.fill(x + Int((cos(angle) * distance).rounded()), y + Int((sin(angle) * distance).rounded()), 2, 2, color)
                }
            }
        } else {
            for (dx, dy, width) in [(-8, -6, 6), (3, 2, 7), (-5, 8, 4), (6, -9, 3)] { canvas.fill(x + dx, y + dy, width, 3, tones.crater) }
        }
    }
}
