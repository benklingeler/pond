import Foundation

/// Clock and info line, one pixel per point. Equal panels look the same, so nothing is drawn while nothing changes.
struct InfoPanel: Equatable {
    enum Action { case setTown, toggleSaver }

    struct Entry: Equatable {
        let icon: Icon
        let color: Pixel
        let text: String
        var textColor = Palette.text
        var action: Action?
    }

    var clock: String
    var entries: [Entry]

    private static let clockScale = 10, textScale = 3, iconGap = 7, entryGap = 26, lineGap = 16
    static let height = PixelFont.height * clockScale + lineGap + Icon.size

    private static func width(_ entry: Entry) -> Int {
        Icon.size + (entry.text.isEmpty ? 0 : iconGap + PixelFont.width(entry.text, scale: textScale))
    }

    func render() -> (canvas: Canvas, areas: [(x: Range<Int>, action: Action)]) {
        let line = entries.reduce(0) { $0 + Self.width($1) + Self.entryGap }
        var canvas = Canvas(width: max(line, PixelFont.width(clock, scale: Self.clockScale)), height: Self.height)
        canvas.text(clock, x: 0, y: 0, scale: Self.clockScale, color: Palette.clock)

        var x = 0, areas: [(x: Range<Int>, action: Action)] = []
        let y = Self.height - Icon.size
        for entry in entries {
            canvas.icon(entry.icon, x: x, y: y, color: entry.color)
            canvas.text(entry.text, x: x + Icon.size + Self.iconGap, y: y + (Icon.size - PixelFont.height * Self.textScale + 1) / 2, scale: Self.textScale, color: entry.textColor)
            if let action = entry.action { areas.append((x..<x + Self.width(entry), action)) }
            x += Self.width(entry) + Self.entryGap
        }
        return (canvas, areas)
    }
}

extension InfoPanel {
    static func make(now: Date, settings: Settings, weather: WeatherState, meeting: Date?, battery: Battery?, saving: Bool) -> InfoPanel {
        var entries: [Entry] = []
        if settings.shows(.weather) { entries.append(entry(weather)) }
        if settings.shows(.date) {
            entries.append(Entry(icon: .calendar, color: Palette.red, text: dateFormat.string(from: now).uppercased()))
        }
        if settings.shows(.meeting), let meeting {
            let minutes = Int((meeting.timeIntervalSince(now) / 60).rounded(.up))
            entries.append(Entry(
                icon: .clock, color: Palette.violet, text: minutes > 15 ? timeFormat.string(from: meeting) : minutes > 0 ? "IN \(minutes) MIN" : "NOW",
                textColor: minutes > 15 ? Palette.text : Palette.amber))
        }
        // On mains power a full battery is no news.
        if settings.shows(.battery), let battery, battery.isDischarging || battery.percent <= 20 || saving {
            entries.append(entry(battery, saving: saving))
        } else if saving {
            entries.append(Entry(icon: .leaf, color: Palette.green, text: "", action: .toggleSaver))
        }
        return InfoPanel(clock: timeFormat.string(from: now), entries: entries)
    }

    private static func entry(_ state: WeatherState) -> Entry {
        switch state {
        case .noTown: Entry(icon: .cloud, color: Palette.cloud, text: "SET TOWN", action: .setTown)
        case .unknown: Entry(icon: .cloud, color: Palette.flakeNear, text: "-")
        case .known(let weather): Entry(icon: weather.icon, color: weather.color, text: "\(Int(weather.temperature.rounded()))°")
        }
    }

    private static func entry(_ battery: Battery, saving: Bool) -> Entry {
        let icon: Icon = saving ? .leaf : battery.percent <= 20 ? .batteryLow : battery.percent <= 70 ? .batteryMedium : .batteryFull
        return Entry(icon: icon, color: battery.percent <= 20 ? Palette.red : Palette.green, text: "\(battery.percent)%", action: .toggleSaver)
    }

    private static func format(_ pattern: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_GB")
        formatter.dateFormat = pattern
        return formatter
    }

    private static let timeFormat = format("HH:mm")
    private static let dateFormat = format("EEE d MMM")
}
