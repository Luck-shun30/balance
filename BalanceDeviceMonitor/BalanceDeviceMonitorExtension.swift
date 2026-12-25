import DeviceActivity
import Foundation
import WidgetKit

/// Runs in the background whenever Apple Screen Time starts a daily interval or
/// cumulative usage crosses a registered Work/Relax milestone.
@objc(BalanceDeviceMonitorExtension)
final class BalanceDeviceMonitorExtension: DeviceActivityMonitor {
    override func intervalDidStart(for activity: DeviceActivityName) {
        super.intervalDidStart(for: activity)
        reloadWidgetsIfLogChanges {
            ScreenTimeMonitorBridge.recordIntervalStart(at: Date())
        }
    }

    override func eventDidReachThreshold(
        _ event: DeviceActivityEvent.Name,
        activity: DeviceActivityName
    ) {
        super.eventDidReachThreshold(event, activity: activity)
        reloadWidgetsIfLogChanges {
            ScreenTimeMonitorBridge.recordThresholdReached(
                eventName: event.rawValue,
                at: Date()
            )
        }
    }

    /// Several schedules start together, and restarting them replays past milestones.
    /// Reload only for new numbers, because WidgetKit limits reloads per day.
    private func reloadWidgetsIfLogChanges(_ record: () -> Void) {
        let before = ScreenTimeMonitorBridge.loadLog()
        record()
        if ScreenTimeMonitorBridge.loadLog() != before {
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}
