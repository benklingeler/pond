import Foundation

/// The colors of the pond at one moment: nearly black at night, a light gray with a little blue by day.
struct Tones {
    /// Not darker than 0xC2CDD5, or macOS keeps the dark menu bar with its dark fade.
    static let daySky: UInt32 = 0xC6D0D8
    static let nightSky: UInt32 = 0x101011

    /// 0 at night, 1 by day, in between at dawn and dusk.
    let day: Double
    /// Whether the background is light, so that the text on it has to be dark. macOS gets a matching wallpaper.
    let isLight: Bool
    private let tint: Double

    let sky: Pixel
    /// Sunny side, shaded side and snow.
    let mountains: [Pixel]
    let fog: Pixel
    let fogBank: Pixel
    let water: Pixel
    let deepWater: [Pixel]
    let crest: Pixel
    let cloud: Pixel
    let star: Pixel
    let sun: Pixel
    /// Flat rings around the sun, from the outer to the inner one.
    let halo: [Pixel]
    let moon: Pixel
    let crater: Pixel
    let rain: (far: Pixel, near: Pixel)
    let snow: (far: Pixel, near: Pixel)
    /// The side of a snowball that faces away from the light.
    let snowShade: Pixel
    let ice: Pixel
    let iceEdge: Pixel
    let iceShine: Pixel
    let insect: Pixel
    let text: Pixel
    let clock: Pixel
    let faint: Pixel

    /// `tint` is 0 for plain gray and 1 for the usual colors. `cloudiness` goes from 0 to 1 and grays the day.
    init(light: SkyLight, cloudiness: Double, tint: Double) {
        let day = light.daylight, isLight = light.isLight
        self.day = day
        self.isLight = isLight
        self.tint = tint
        func tone(_ night: UInt32, _ noon: UInt32) -> Pixel { mix(rgb(night), rgb(noon), day).saturated(tint) }
        /// Jumps at dawn and dusk, because everything in between would be as gray as the background.
        func ink(_ night: UInt32, dusk: UInt32, noon: UInt32) -> Pixel { isLight ? rgb(noon) : mix(rgb(night), rgb(dusk), day / SkyLight.lightFrom) }

        let noon = mix(rgb(Self.daySky), rgb(0xB2BBC2), cloudiness)
        let dawn = mix(rgb(0x5A3A2C), rgb(0xC8AFA2), day)
        let sky = mix(mix(rgb(Self.nightSky), noon, day), dawn, light.glow * (0.45 - 0.25 * cloudiness)).saturated(tint)
        let water = tone(0x181E24, 0x7C93A4)
        self.sky = sky
        self.water = water
        deepWater = [tone(0x151A20, 0x728898), tone(0x13171C, 0x687D8D)]
        let rock = tone(0x2A2C32, 0x7D8F9D)
        let slopes = [(0.22, 0.13), (0.4, 0.25)].map { mix(sky, rock, $0.0 + ($0.1 - $0.0) * day) }
        mountains = slopes + [mix(sky, rgb(0xF6F8F9), 0.1 + 0.25 * day)]
        fog = mix(sky, tone(0x2A3038, 0x8FA3B2), 0.34 + 0.04 * day)
        // By day about as light as the sky, so that a bank only shows in front of a mountain.
        fogBank = mix(sky, fog, 1 - 0.9 * day)
        crest = tone(0x343D45, 0xC3D0D9)
        cloud = mix(sky, mix(rgb(0x8C8C92), rgb(0xF6F8F9), day), 0.1 + 0.32 * day)
        star = rgb(0x4A4A50)
        let shine = max(0, 1 - 0.75 * cloudiness)
        sun = mix(sky, rgb(0xF1DFA0).saturated(tint), 0.45 + 0.55 * shine)
        halo = [0.06, 0.12, 0.2].map { [sun] in mix(sky, sun, $0 * shine) }
        moon = rgb(0x3E3E43)
        crater = rgb(0x343438)
        rain = (tone(0x303B45, 0x8399A8), tone(0x495A68, 0x64819A))
        snow = (tone(0x3B3B3E, 0xD3DADF), tone(0x5C5C60, 0xF7F9FA))
        snowShade = mix(snow.near, water, 0.28)
        ice = mix(water, crest, 0.62)
        iceEdge = mix(water, crest, 0.34)
        iceShine = mix(ice, snow.near, 0.45)
        insect = tone(0x6F9FC0, 0x3E6480)
        text = ink(0x7C7C82, dusk: 0xEDEDEF, noon: 0x252E35)
        clock = ink(0x6A6A70, dusk: 0xE4E4E6, noon: 0x323C44)
        faint = ink(0x55555A, dusk: 0xA8A8AC, noon: 0x56626B)
    }

    /// Plants, stones and pads are written down in their colors at night. By day they are `gain` times brighter on top.
    func lit(_ color: Pixel, gain: Double = 1.2) -> Pixel {
        let channels = [16, 8, 0].map { min(Double(color >> $0 & 0xFF) * (1 + gain * day), 255) }
        return channels.reduce(0xFF) { $0 << 8 | Pixel($1) }.saturated(tint * 0.75)
    }

    /// The icon colors are made for a dark background.
    func icon(_ color: Pixel) -> Pixel { isLight ? mix(color, rgb(0x101418), 0.42) : color }
}

func mix(_ a: Pixel, _ b: Pixel, _ share: Double) -> Pixel {
    let share = Int(min(max(share, 0), 1) * 256)
    func channel(_ shift: Pixel) -> Pixel {
        let from = Int(a >> shift & 0xFF), to = Int(b >> shift & 0xFF)
        return Pixel(from + (to - from) * share / 256) << shift
    }
    return 0xFF00_0000 | channel(16) | channel(8) | channel(0)
}

extension Pixel {
    /// 0 makes a color gray, 1 leaves it as it is, more makes it stronger.
    func saturated(_ amount: Double) -> Pixel {
        guard amount != 1 else { return self }
        let channels = [16, 8, 0].map { Double(self >> $0 & 0xFF) }
        let gray = channels[0] * 0.3 + channels[1] * 0.59 + channels[2] * 0.11
        return channels.reduce(0xFF) { $0 << 8 | Pixel(Swift.min(Swift.max(gray + ($1 - gray) * amount, 0), 255)) }
    }
}
