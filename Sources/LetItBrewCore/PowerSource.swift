import Foundation
import IOKit.ps

public struct IOKitPowerSource: Sendable {
    public init() {}

    public func current() -> PowerState {
        let processInfo = ProcessInfo.processInfo
        let thermal = processInfo.thermalState
        let lowPowerModeEnabled = processInfo.isLowPowerModeEnabled

        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue()
                  as? [CFTypeRef]
        else {
            return PowerState(onBattery: false, batteryPercent: 100, thermal: thermal,
                              lowPowerModeEnabled: lowPowerModeEnabled, trusted: false)
        }

        if sources.isEmpty {
            return PowerState(onBattery: false, batteryPercent: 100, thermal: thermal,
                              lowPowerModeEnabled: lowPowerModeEnabled)
        }

        for source in sources {
            guard let description = IOPSGetPowerSourceDescription(snapshot, source)?
                .takeUnretainedValue() as? [String: Any] else { continue }

            guard let state = description[kIOPSPowerSourceStateKey] as? String,
                  state == kIOPSACPowerValue || state == kIOPSBatteryPowerValue
                      || state == kIOPSOffLineValue,
                  let capacity = description[kIOPSCurrentCapacityKey] as? Int,
                  let maximum = description[kIOPSMaxCapacityKey] as? Int,
                  maximum > 0,
                  0...maximum ~= capacity
            else { continue }

            let onBattery = state == kIOPSBatteryPowerValue
            let ratio = Double(capacity) / Double(maximum)
            let percent = min(100, max(0, Int((ratio * 100).rounded())))

            return PowerState(onBattery: onBattery, batteryPercent: percent, thermal: thermal,
                              lowPowerModeEnabled: lowPowerModeEnabled)
        }

        return PowerState(onBattery: false, batteryPercent: 100, thermal: thermal,
                          lowPowerModeEnabled: lowPowerModeEnabled, trusted: false)
    }
}
