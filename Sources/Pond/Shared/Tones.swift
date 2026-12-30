import Foundation

/// The colors of the pond at one moment: gray with a little blue at night, a dim warm yellow sky over blue water by day.
struct Tones {
    /// 0 at night, 1 by day, in between at dawn and dusk.
    let day: Double
    private let tint: Double

    let sky: Pixel
    let backWaves: [Pixel]
    let water: Pixel
    let deepWater: [Pixel]
    let crest: Pixel
    let cloud: Pixel
    let star: Pixel
    let sun: Pixel
    let moon: Pixel
    let crater: Pixel
    let rain: (far: Pixel, near: Pixel)
    let snow: (far: Pixel, near: Pixel)
    let text: Pixel
    let clock: Pixel
    let faint: Pixel

    /// `tint` is 0 for plain gray and 1 for the usual colors. `cloudiness` goes from 0 to 1 and grays the day.
    init(light: SkyLight, cloudiness: Double, tint: Double) {
        let day = light.daylight
        self.day = day
        self.tint = tint
        func tone(_ night: UInt32, _ noon: UInt32) -> Pixel { mix(rgb(night), rgb(noon), day).saturated(tint) }

        let noon = mix(rgb(0x766A31), rgb(0x5C5837), cloudiness * 0.7)
        let clear = mix(rgb(0x101011), noon, day)
        sky = mix(clear, rgb(0x5A3524), light.glow * (0.5 - 0.3 * cloudiness)).saturated(tint)
        water = tone(0x17212C, 0x2B4A63)
        deepWater = [tone(0x141D27, 0x264258), tone(0x111922, 0x213A4E)]
        backWaves = [0.22, 0.45, 0.7].map { [sky, water] in mix(sky, water, $0) }
        crest = tone(0x33424F, 0x6189A6)
        cloud = mix(sky, mix(rgb(0x8C8C92), rgb(0xFFF6D0).saturated(tint), day), 0.1 + 0.07 * day)
        star = tone(0x4A4A50, 0x4A4A50)
        sun = mix(rgb(0xDBBE55).saturated(tint), sky, max(0, cloudiness - 0.5) * 1.2)
        moon = rgb(0x3E3E43)
        crater = rgb(0x343438)
        rain = (tone(0x2B4054, 0x456A87), tone(0x44657F, 0x6491B3))
        snow = (tone(0x3B3B3E, 0x77756E), tone(0x5C5C60, 0xA9A79E))
        text = tone(0x7C7C82, 0xC9C6BA)
        clock = tone(0x6A6A70, 0xB5B2A7)
        faint = tone(0x55555A, 0x9A978C)
    }

    /// Plants, stones and pads are written down in their colors at night, the day makes them brighter.
    func lit(_ color: Pixel) -> Pixel {
        let brightness = 1 + 0.75 * day
        let channels = [16, 8, 0].map { min(Double(color >> $0 & 0xFF) * brightness, 255) }
        return channels.reduce(0xFF) { $0 << 8 | Pixel($1) }.saturated(tint)
    }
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
