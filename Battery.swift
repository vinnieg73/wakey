// The battery: on battery power or not, and how full it is. Used by the low-battery rule.
import Foundation
import IOKit.ps

/// The internal battery's state (public IOKit power sources API). nil without an internal battery
/// (a desktop Mac) or when it can't be read.
func batteryStatus() -> BatteryStatus? {
    guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
          let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() else { return nil }
    for source in list as [CFTypeRef] {
        guard let d = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
              d[kIOPSTypeKey] as? String == kIOPSInternalBatteryType else { continue }
        guard let now = d[kIOPSCurrentCapacityKey] as? Int, let full = d[kIOPSMaxCapacityKey] as? Int, full > 0 else { return nil }
        let onBattery = d[kIOPSPowerSourceStateKey] as? String == kIOPSBatteryPowerValue
        return (onBattery: onBattery, percent: Int((Double(now) * 100 / Double(full)).rounded()))
    }
    return nil
}
