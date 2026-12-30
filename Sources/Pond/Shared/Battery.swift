import Foundation
import IOKit.ps

struct Battery: Equatable {
    let percent: Int
    let isDischarging: Bool

    /// Nil on a Mac without a battery.
    static func read() -> Battery? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
            let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef]
        else { return nil }
        for source in sources {
            guard let values = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                values[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                let level = values[kIOPSCurrentCapacityKey] as? Int
            else { continue }
            return Battery(percent: level, isDischarging: values[kIOPSPowerSourceStateKey] as? String == kIOPSBatteryPowerValue)
        }
        return nil
    }
}
