import Foundation

/// Where the sun or the moon stands. The sun crosses the sky from sunrise to sunset, the moon from sunset to sunrise.
struct SkyLight {
    let isDay: Bool
    /// 0 when it rises on the left, 1 when it sets on the right.
    let progress: Double

    init(isDay: Bool, progress: Double) {
        self.isDay = isDay
        self.progress = progress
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
        isDay = sinceSunrise >= 0 && sinceSunset < 0
        progress = isDay ? sinceSunrise / (2 * halfDay) : (sinceSunset < 0 ? sinceSunset + day : sinceSunset) / (day - 2 * halfDay)
    }

    private static let radius = 17

    /// Drawn before the waves, so it rises and sets behind them.
    func draw(on canvas: inout Canvas, leftEdge: Int, horizon: Double) {
        let margin = Double(Self.radius + 14), left = Double(leftEdge) + margin, right = Double(canvas.width) - margin
        let low = horizon + 26, high = Double(canvas.height) * 0.17
        let x = Int(left + (right - left) * progress), y = Int(low - (low - high) * sin(.pi * progress))
        let color = isDay ? rgb(0x6A5531) : rgb(0x3A3A3E)
        for row in -Self.radius...Self.radius {
            let half = Int((pow(Double(Self.radius) + 0.5, 2) - Double(row * row)).squareRoot())
            canvas.fill(x - half, y + row, half * 2 + 1, 1, color)
        }
        guard !isDay else { return }
        for (dx, dy, width) in [(-8, -6, 6), (3, 2, 7), (-5, 8, 4), (6, -9, 3)] { canvas.fill(x + dx, y + dy, width, 3, rgb(0x323236)) }
    }
}
