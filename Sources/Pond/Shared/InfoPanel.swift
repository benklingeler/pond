import Foundation

/// Clock and info line, in pond pixels. Equal panels look the same, so nothing is drawn while nothing changes.
struct InfoPanel: Equatable {
    enum Action { case setTown, toggleSaver }

    struct Entry: Equatable {
        let icon: Icon
        let color: Pixel
        let text: String
        let textColor: Pixel
        var action: Action?
    }

    let clock: String
    let clockColor: Pixel
    let entries: [Entry]

    private static let iconGap = 4, entryGap = 14, lineGap = 11
    static let height = PixelFont.large.height + lineGap + Icon.size

    private static func width(_ entry: Entry) -> Int { Icon.size + iconGap + PixelFont.small.width(entry.text) }

    /// `highlight` underlines the entry with this action.
    func render(highlight: Action? = nil) -> (canvas: Canvas, areas: [(x: Range<Int>, action: Action)]) {
        let line = entries.reduce(0) { $0 + Self.width($1) + Self.entryGap }
        var canvas = Canvas(width: max(1, line, PixelFont.large.width(clock)), height: Self.height + 3)
        canvas.text(clock, x: 0, y: 0, font: .large, color: clockColor)

        var x = 0, areas: [(x: Range<Int>, action: Action)] = []
        let y = Self.height - Icon.size
        for entry in entries {
            canvas.icon(entry.icon, x: x, y: y, color: entry.color)
            canvas.text(entry.text, x: x + Icon.size + Self.iconGap, y: y + (Icon.size - PixelFont.small.height) / 2, color: entry.textColor)
            if let action = entry.action {
                areas.append((x - 4..<x + Self.width(entry) + 4, action))
                if action == highlight { canvas.fill(x, Self.height + 2, Self.width(entry), 1, entry.textColor) }
            }
            x += Self.width(entry) + Self.entryGap
        }
        return (canvas, areas)
    }

    /// The lower left corner of the pond, above the water.
    static func origin(scene: PondScene, inset: Int) -> (x: Int, y: Int) { (inset + 20, Int(scene.waterline(0)) - 24 - height) }
}

extension InfoPanel {
    static func make(now: Date, settings: Settings, meeting: Date?, battery: Battery?, tones: Tones) -> InfoPanel {
        let isHalfDay = settings.hourCycle == .half
        var entries: [Entry] = []
        if settings.shows(.weather) { entries.append(entry(settings.weatherState(now: now), unit: settings.temperatureUnit, tones)) }
        if settings.shows(.date) {
            entries.append(Entry(icon: .calendar, color: tones.icon(Palette.red), text: dateFormat.string(from: now).uppercased(), textColor: tones.text))
        }
        if settings.shows(.meeting), let meeting {
            let minutes = Int((meeting.timeIntervalSince(now) / 60).rounded(.up))
            let start = (isHalfDay ? halfDayMeetingFormat : timeFormat).string(from: meeting).uppercased()
            entries.append(
                Entry(
                    icon: .clock, color: tones.icon(Palette.violet), text: minutes > 15 ? start : minutes > 0 ? "IN \(minutes) MIN" : "NOW",
                    textColor: minutes > 15 ? tones.text : tones.icon(Palette.amber)))
        }
        if settings.shows(.battery), let battery { entries.append(entry(battery, isSaving: settings.isSaving, tones)) }
        let clock = settings.shows(.clock) ? (isHalfDay ? halfDayFormat : timeFormat).string(from: now) : ""
        return InfoPanel(clock: clock, clockColor: tones.clock, entries: entries)
    }

    private static func entry(_ state: WeatherState, unit: Settings.TemperatureUnit, _ tones: Tones) -> Entry {
        switch state {
        case .noTown: Entry(icon: .cloud, color: tones.icon(Palette.cloud), text: "SET TOWN", textColor: tones.text, action: .setTown)
        case .unknown: Entry(icon: .cloud, color: tones.faint, text: "-", textColor: tones.text)
        case .known(let weather): Entry(icon: weather.icon, color: tones.icon(weather.color), text: unit.text(weather.temperature), textColor: tones.text)
        }
    }

    /// Bars while the pond moves, a green leaf in the battery while it saves energy.
    private static func entry(_ battery: Battery, isSaving: Bool, _ tones: Tones) -> Entry {
        let isLow = battery.percent <= 20
        let bars: Icon = isLow ? .batteryLow : battery.percent <= 70 ? .batteryMedium : .batteryFull
        let color = isSaving ? tones.icon(Palette.green) : isLow ? tones.icon(Palette.red) : tones.text
        return Entry(icon: isSaving ? .batterySaver : bars, color: color, text: "\(battery.percent)%", textColor: color, action: .toggleSaver)
    }

    private static func format(_ pattern: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_GB")
        formatter.dateFormat = pattern
        return formatter
    }

    private static let timeFormat = format("HH:mm")
    private static let halfDayFormat = format("h:mm")
    private static let halfDayMeetingFormat = format("h:mm a")
    private static let dateFormat = format("EEE d MMM")
}
