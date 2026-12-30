import Foundation
import Observation

/// Everything that survives a restart. The app keeps it in its user defaults, the screen saver reads the same file.
@Observable
final class Settings {
    enum Info: String, CaseIterable {
        case clock = "Clock", weather = "Weather", date = "Date", meeting = "Next meeting", battery = "Battery"
    }

    enum SkyMode: String, CaseIterable {
        case real = "Follows the real sun", day = "Always day", night = "Always night"

        var label: String { self == .real ? "Real sun" : self == .day ? "Day" : "Night" }
    }

    enum SkyWeather: String, CaseIterable {
        case real = "Real", clear = "Clear", rain = "Rain", snow = "Snow"
    }

    enum TemperatureUnit: String, CaseIterable {
        case celsius = "°C", fahrenheit = "°F"

        func text(_ celsius: Double) -> String { "\(Int((self == .celsius ? celsius : celsius * 9 / 5 + 32).rounded()))°" }
    }

    enum HourCycle: Int, CaseIterable {
        case full = 24, half = 12
    }

    enum Displays: String, CaseIterable {
        case all = "All displays", main = "Main display"
    }

    enum Saver: String, CaseIterable {
        case never = "Never", withoutCharger = "Without the charger", always = "Always"
    }

    enum Tint: String, CaseIterable {
        case gray = "Gray", slight = "Slight", strong = "Strong"

        var amount: Double { self == .gray ? 0 : self == .slight ? 1 : 1.7 }
    }

    /// Points per pixel of the pond.
    enum PixelSize: Int, CaseIterable {
        case small = 2, medium, large

        var label: String { self == .small ? "Small" : self == .medium ? "Medium" : "Large" }
    }

    /// Is told the key and the new value of everything that changes.
    @ObservationIgnored private let save: (String, Any?) -> Void

    /// True while the pond stands still to save energy.
    var isSaving: Bool { didSet { save("saving", isSaving) } }
    /// Turns the saver on without the charger and off with it.
    var savesOnBattery: Bool { didSet { save("savesOnBattery", savesOnBattery) } }
    var skyMode: SkyMode { didSet { save("sky", skyMode.rawValue) } }
    var tint: Tint { didSet { save("tint", tint.rawValue) } }
    var pixelSize: PixelSize { didSet { save("pixel", pixelSize.rawValue) } }
    /// Versions before 0.3 know only `weatherInSky`, so it stays in step.
    var skyWeather: SkyWeather {
        didSet {
            save("skyWeather", skyWeather.rawValue)
            save("weatherInSky", skyWeather == .real)
        }
    }
    var temperatureUnit: TemperatureUnit { didSet { save("temperatureUnit", temperatureUnit.rawValue) } }
    var hourCycle: HourCycle { didSet { save("hourCycle", hourCycle.rawValue) } }
    var displays: Displays { didSet { save("displays", displays.rawValue) } }
    var hasBall: Bool { didSet { save("ball", hasBall) } }
    var duckCount: Int { didSet { save("duckCount", duckCount) } }
    var hidden: Set<Info> { didSet { save("hidden", hidden.map(\.rawValue).sorted()) } }
    var town: Town? { didSet { save("town", town.flatMap { try? JSONEncoder().encode($0) }) } }
    var weather: Weather? { didSet { save("weather", weather.flatMap { try? JSONEncoder().encode($0) }) } }

    @ObservationIgnored private let values: [String: Any]

    init(values: [String: Any], save: @escaping (String, Any?) -> Void = { _, _ in }) {
        func decoded<T: Decodable>(_ type: T.Type, _ key: String) -> T? { (values[key] as? Data).flatMap { try? JSONDecoder().decode(type, from: $0) } }
        self.values = values
        self.save = save
        isSaving = values["saving"] as? Bool ?? false
        savesOnBattery = values["savesOnBattery"] as? Bool ?? true
        skyMode = (values["sky"] as? String).flatMap(SkyMode.init) ?? .real
        tint = (values["tint"] as? String).flatMap(Tint.init) ?? .slight
        pixelSize = (values["pixel"] as? Int).flatMap(PixelSize.init) ?? .medium
        skyWeather = (values["skyWeather"] as? String).flatMap(SkyWeather.init) ?? (values["weatherInSky"] as? Bool == false ? .clear : .real)
        temperatureUnit = (values["temperatureUnit"] as? String).flatMap(TemperatureUnit.init) ?? .celsius
        hourCycle = (values["hourCycle"] as? Int).flatMap(HourCycle.init) ?? .full
        displays = (values["displays"] as? String).flatMap(Displays.init) ?? .all
        hasBall = values["ball"] as? Bool ?? true
        hidden = Set((values["hidden"] as? [String] ?? []).compactMap(Info.init))
        town = decoded(Town.self, "town")
        weather = decoded(Weather.self, "weather")
        duckCount = values["duckCount"] as? Int ?? decoded([DuckCare].self, "ducks")?.count ?? 3
    }

    /// What a new user starts with, taken from the Mac. The defaults above are for users of versions without these settings.
    static func firstValues(for locale: Locale) -> [String: Any] {
        let unit: TemperatureUnit = UnitTemperature(forLocale: locale) == .fahrenheit ? .fahrenheit : .celsius
        let hours: HourCycle = [.oneToTwelve, .zeroToEleven].contains(locale.hourCycle) ? .half : .full
        return ["temperatureUnit": unit.rawValue, "hourCycle": hours.rawValue]
    }

    func shows(_ info: Info) -> Bool { !hidden.contains(info) }

    var needsWeather: Bool { shows(.weather) || skyWeather == .real }

    /// The two saver settings as one choice. A click on the battery still changes `isSaving` alone.
    var saver: Saver {
        get { savesOnBattery ? .withoutCharger : isSaving ? .always : .never }
        set {
            savesOnBattery = newValue == .withoutCharger
            if newValue != .withoutCharger { isSaving = newValue == .always }
        }
    }

    func weatherState(now: Date) -> WeatherState { WeatherState(town: town, weather: weather, now: now) }

    func light(now: Date) -> SkyLight {
        switch skyMode {
        case .real: SkyLight(at: now, town: town)
        case .day: SkyLight(isDay: true, progress: 0.3)
        case .night: SkyLight(isDay: false, progress: 0.7)
        }
    }

    /// The ducks as they are now, including the time that passed since they were saved.
    func loadDucks(now: Date) -> [DuckCare] {
        let saved = (values["ducks"] as? Data).flatMap { try? JSONDecoder().decode([DuckCare].self, from: $0) } ?? []
        let passed = max(0, now.timeIntervalSince1970 - (values["ducksSaved"] as? Double ?? 0))
        saved.forEach { $0.pass(passed) }
        return saved.prefix(duckCount) + (0..<max(0, duckCount - saved.count)).map { _ in DuckCare() }
    }

    func save(ducks: [DuckCare], now: Date) {
        save("ducks", try? JSONEncoder().encode(ducks))
        save("ducksSaved", now.timeIntervalSince1970)
    }
}

extension PondScene {
    /// Brings the pond in line with the settings, the weather and the time.
    func apply(_ settings: Settings, now: Date) {
        light = settings.light(now: now)
        tint = settings.tint.amount
        setBall(settings.hasBall)
        switch (settings.skyWeather, settings.weatherState(now: now)) {
        case (.real, .known(let weather)): setWeather(falling: weather.falling, clouds: weather.clouds)
        case (.real, _), (.clear, _): setWeather(falling: .nothing, clouds: 0)
        case (.rain, _): setWeather(falling: .rain, clouds: 5)
        case (.snow, _): setWeather(falling: .snow, clouds: 5)
        }
        let hour = Calendar.current.component(.hour, from: now)
        isNight = hour >= 23 || hour < 7
    }
}
