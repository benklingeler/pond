import Foundation

/// Everything that survives a restart, kept in the user defaults of the app.
final class Settings {
    enum Info: String, CaseIterable {
        case weather = "Weather", date = "Date", meeting = "Next meeting", battery = "Battery"
    }

    enum Saver: String, CaseIterable {
        case automatic = "Automatic on battery", on = "On", off = "Off"

        /// The word on the wallpaper, where a click moves on to the next mode.
        var short: String { self == .automatic ? "AUTO" : rawValue.uppercased() }
        var next: Saver {
            switch self {
            case .automatic: .on
            case .on: .off
            case .off: .automatic
            }
        }
    }

    private let store = UserDefaults.standard

    var saver: Saver {
        get { store.string(forKey: "saver").flatMap(Saver.init) ?? .automatic }
        set { store.set(newValue.rawValue, forKey: "saver") }
    }

    var town: Town? {
        get { store.data(forKey: "town").flatMap { try? JSONDecoder().decode(Town.self, from: $0) } }
        set { store.set(newValue.flatMap { try? JSONEncoder().encode($0) }, forKey: "town") }
    }

    func shows(_ info: Info) -> Bool { !(store.stringArray(forKey: "hidden") ?? []).contains(info.rawValue) }

    func toggle(_ info: Info) {
        var hidden = Set(store.stringArray(forKey: "hidden") ?? [])
        if hidden.remove(info.rawValue) == nil { hidden.insert(info.rawValue) }
        store.set(hidden.sorted(), forKey: "hidden")
    }

    /// The ducks as they are now, including the time that passed since they were saved.
    func loadDucks(now: Date) -> [DuckCare] {
        guard let data = store.data(forKey: "ducks"), let ducks = try? JSONDecoder().decode([DuckCare].self, from: data), !ducks.isEmpty else {
            return (0..<3).map { _ in DuckCare() }
        }
        let passed = max(0, now.timeIntervalSince1970 - store.double(forKey: "ducksSaved"))
        ducks.forEach { $0.pass(passed) }
        return ducks
    }

    func save(ducks: [DuckCare], now: Date) {
        store.set(try? JSONEncoder().encode(ducks), forKey: "ducks")
        store.set(now.timeIntervalSince1970, forKey: "ducksSaved")
    }
}
