import DeviceActivity
import Foundation
import WidgetKit

/// Runs in the background whenever Apple Screen Time starts a daily interval or
/// cumulative usage crosses a registered Work/Relax milestone.
@objc(BalanceDeviceMonitorExtension)
final class BalanceDeviceMonitorExtension: DeviceActivityMonitor {
    override func intervalDidStart(for activity: DeviceActivityName) {
        super.intervalDidStart(for: activity)
        ScreenTimeMonitorBridge.recordIntervalStart(at: Date())
        WidgetCenter.shared.reloadAllTimelines()
    }

    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        WidgetCenter.shared.reloadAllTimelines()
    }

    override func eventDidReachThreshold(
        _ event: DeviceActivityEvent.Name,
        activity: DeviceActivityName
    ) {
        super.eventDidReachThreshold(event, activity: activity)
        ScreenTimeMonitorBridge.recordThresholdReached(
            eventName: event.rawValue,
            at: Date()
        )
        WidgetCenter.shared.reloadAllTimelines()
    }
}
