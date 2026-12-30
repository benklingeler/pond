import EventKit
import Foundation
import IOKit.ps

// MARK: Weather

nonisolated struct Town: Codable, Equatable {
    let name: String
    let country: String?
    let latitude: Double
    let longitude: Double

    var label: String { country.map { "\(name), \($0)" } ?? name }
}

struct Weather {
    let temperature: Double
    let code: Int
    let isDay: Bool

    var falling: Falling {
        switch code {
        case 71...77, 85, 86: .snow
        case 51...67, 80...82, 95...99: .rain
        default: .nothing
        }
    }

    var icon: Icon {
        switch code {
        case 0, 1: isDay ? .sun : .moon
        case 2: isDay ? .cloudSun : .cloudMoon
        case 95...99: .zap
        default: falling == .snow ? .snowflake : falling == .rain ? .rain : .cloud
        }
    }

    var color: Pixel {
        switch code {
        case 0, 1, 2: isDay ? Palette.amber : Palette.ice
        case 95...99: Palette.amber
        default: falling == .snow ? Palette.ice : falling == .rain ? Palette.blue : Palette.cloud
        }
    }
}

enum WeatherState {
    case noTown, unknown
    case known(Weather)

    var falling: Falling {
        if case .known(let weather) = self { weather.falling } else { .nothing }
    }
}

/// Weather data by Open-Meteo.com. The only thing it is sent is the town, or its rounded position.
enum OpenMeteo {
    private nonisolated struct Forecast: Decodable {
        struct Current: Decodable {
            let temperature_2m: Double
            let weather_code: Int
            let is_day: Int
        }
        let current: Current
    }

    private nonisolated struct Search: Decodable {
        let results: [Town]?
    }

    static func current(in town: Town) async throws -> Weather {
        let position = [("latitude", town.latitude), ("longitude", town.longitude)].map { URLQueryItem(name: $0, value: String(format: "%.2f", $1)) }
        let current = try await get(Forecast.self, "https://api.open-meteo.com/v1/forecast", position + [URLQueryItem(name: "current", value: "temperature_2m,weather_code,is_day")]).current
        return Weather(temperature: current.temperature_2m, code: current.weather_code, isDay: current.is_day == 1)
    }

    static func find(_ name: String) async throws -> Town? {
        try await get(Search.self, "https://geocoding-api.open-meteo.com/v1/search", [URLQueryItem(name: "name", value: name), URLQueryItem(name: "count", value: "1")]).results?.first
    }

    private static func get<T: Decodable & Sendable>(_ type: T.Type, _ address: String, _ query: [URLQueryItem]) async throws -> T {
        let url = URL(string: address)!.appending(queryItems: query)
        let (data, response) = try await URLSession.shared.data(for: URLRequest(url: url, timeoutInterval: 15))
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try JSONDecoder().decode(type, from: data)
    }
}

// MARK: Battery

struct Battery: Equatable {
    let percent: Int
    let isDischarging: Bool

    /// Nil on a Mac without a battery.
    static func read() -> Battery? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for source in sources {
            guard let values = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                  values[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                  let level = values[kIOPSCurrentCapacityKey] as? Int else { continue }
            return Battery(percent: level, isDischarging: values[kIOPSPowerSourceStateKey] as? String == kIOPSBatteryPowerValue)
        }
        return nil
    }
}

// MARK: Next meeting

/// Reads start times from the calendars of the Mac. Titles stay out of the wallpaper on purpose.
final class Meetings: NSObject {
    private let store = EKEventStore()
    private var events: [(start: Date, end: Date)] = []
    private var loaded = Date.distantPast
    var onChange: () -> Void = {}

    var access: EKAuthorizationStatus { EKEventStore.authorizationStatus(for: .event) }

    override init() {
        super.init()
        NotificationCenter.default.addObserver(self, selector: #selector(storeChanged), name: .EKEventStoreChanged, object: store)
    }

    func requestAccess() {
        store.requestFullAccessToEvents { @Sendable [weak self] _, _ in
            Task { @MainActor in self?.reload() }
        }
    }

    /// The meeting that starts next, or started less than five minutes ago.
    func next(after now: Date) -> Date? {
        if now.timeIntervalSince(loaded) > 900 { load(now) }
        return events.first { $0.start > now.addingTimeInterval(-300) }?.start
    }

    private func reload() {
        store.reset()
        loaded = .distantPast
        onChange()
    }

    @objc nonisolated private func storeChanged() {
        Task { @MainActor in
            loaded = .distantPast
            onChange()
        }
    }

    private func load(_ now: Date) {
        loaded = now
        guard access == .fullAccess else { return events = [] }
        let range = store.predicateForEvents(withStart: now.addingTimeInterval(-300), end: now.addingTimeInterval(12 * 3600), calendars: nil)
        events = store.events(matching: range)
            .filter { event in
                !event.isAllDay && event.status != .canceled
                    && event.attendees?.first(where: \.isCurrentUser)?.participantStatus != .declined
            }
            .map { ($0.startDate, $0.endDate) }
            .sorted { $0.0 < $1.0 }
    }
}
