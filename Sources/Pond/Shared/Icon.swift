/// Pixelarticons by Gerrit Halfmann (MIT, see LICENSE-ICONS.md), taken from icons-d2 (icons.d2studio.dev) at half size.
/// Each icon is 12 rows of 12 bits, three hex digits per row. `sun`, `cloudSun`, `snowflake` and `clock` are redrawn
/// for this size, `rain` is their cloud with drops added.
struct Icon: Equatable {
    static let size = 12
    let rows: [Int]

    private init(_ hex: String) {
        let digits = Array(hex)
        rows = stride(from: 0, to: digits.count, by: 3).map { Int(String(digits[$0..<$0 + 3]), radix: 16) ?? 0 }
    }

    static let sun = Icon("0000400402080e0110d161100e0208040040")
    static let moon = Icon("0001e024048048048244643a2021040f8000")
    static let cloud = Icon("0000000700883044868098018017fe000000")
    static let cloudSun = Icon("0000101010380440050c43284904103e0000")
    static let cloudMoon = Icon("00007809012212601a0c23244904103e0000")
    static let snowflake = Icon("0000401500e0444248ffe2484440e0150040")
    static let zap = Icon("0200600a012023e4027c4048050060040000")
    static let calendar = Icon("0001103f84047fc4044044044044043f8000")
    static let clock = Icon("0001f82044424424424224124022041f8000")
    static let batteryLow = Icon("0000003fc4045065065064043fc000000000")
    static let batteryMedium = Icon("0000003fc4045465465464043fc000000000")
    static let batteryFull = Icon("0000003fc4045565565564043fc000000000")
    static let batterySaver = Icon("0000003fc4344f64e64c65043fc000000000")
    static let rain = Icon("0700883044868098018017fe000124248000")
}
