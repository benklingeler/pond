import Foundation

nonisolated struct Town: Codable, Equatable {
    let name: String
    let country: String?
    let latitude: Double
    let longitude: Double

    var label: String { country.map { "\(name), \($0)" } ?? name }
}

nonisolated struct Weather: Codable, Equatable {
    let temperature: Double
    let code: Int
    let isDay: Bool
    var loaded = Date.now
}

extension Weather {
    var falling: Sky.Falling {
        switch code {
        case 71...77, 85, 86: .snow
        case 51...67, 80...82, 95...99: .rain
        default: .nothing
        }
    }

    var clouds: Int {
        switch code {
        case 0: 0
        case 1: 1
        case 2: 3
        case 3, 45, 48: 6
        default: 5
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

    /// Weather older than three hours is not shown.
    init(town: Town?, weather: Weather?, now: Date) {
        if town == nil {
            self = .noTown
        } else if let weather, now.timeIntervalSince(weather.loaded) < 3 * 3600 {
            self = .known(weather)
        } else {
            self = .unknown
        }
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
        let current = try await get(
            Forecast.self, "https://api.open-meteo.com/v1/forecast", position + [URLQueryItem(name: "current", value: "temperature_2m,weather_code,is_day")]
        ).current
        return Weather(temperature: current.temperature_2m, code: current.weather_code, isDay: current.is_day == 1)
    }

    static func find(_ name: String) async throws -> Town? {
        try await get(Search.self, "https://geocoding-api.open-meteo.com/v1/search", [URLQueryItem(name: "name", value: name), URLQueryItem(name: "count", value: "1")])
            .results?.first
    }

    private static func get<T: Decodable & Sendable>(_ type: T.Type, _ address: String, _ query: [URLQueryItem]) async throws -> T {
        let url = URL(string: address)!.appending(queryItems: query)
        let (data, response) = try await URLSession.shared.data(for: URLRequest(url: url, timeoutInterval: 15))
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try JSONDecoder().decode(type, from: data)
    }
}
