import DeviceActivity
import Foundation
import WidgetKit

/// Runs in the background whenever Apple Screen Time starts a daily interval or
/// cumulative usage crosses a registered Work/Relax milestone.
@objc(BalanceDeviceMonitorExtension)
final class BalanceDeviceMonitorExtension: DeviceActivityMonitor {
    private let reloadQueue = DispatchQueue(label: "com.projectstreak.balance.monitor.reload")
    private var pendingTrailingReload: DispatchWorkItem?
    private let trailingCoalesceDelay: TimeInterval = 1.6

    override func intervalDidStart(for activity: DeviceActivityName) {
        super.intervalDidStart(for: activity)
        let now = Date()
        let log = ScreenTimeMonitorBridge.recordIntervalStart(at: now)
        let total = (log?.totalWorkMinutes ?? 0) + (log?.totalRelaxMinutes ?? 0)
        requestThrottledWidgetReload(now: now, totalMinutes: total, scheduleTrailingCoalesce: false)
    }

    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        let now = Date()
        let log = ScreenTimeMonitorBridge.loadLog()
        let total = (log?.totalWorkMinutes ?? 0) + (log?.totalRelaxMinutes ?? 0)
        requestThrottledWidgetReload(now: now, totalMinutes: total, scheduleTrailingCoalesce: false)
    }

    override func eventDidReachThreshold(
        _ event: DeviceActivityEvent.Name,
        activity: DeviceActivityName
    ) {
        super.eventDidReachThreshold(event, activity: activity)
        let now = Date()
        guard ScreenTimeMonitorBridge.isPlausibleThreshold(eventName: event.rawValue, at: now),
              let outcome = ScreenTimeMonitorBridge.recordThresholdReachedWithOutcome(
            eventName: event.rawValue,
            at: now
        ), outcome.didAdvance else {
            return
        }
        let total = outcome.log.totalWorkMinutes + outcome.log.totalRelaxMinutes
        requestThrottledWidgetReload(now: now, totalMinutes: total, scheduleTrailingCoalesce: true)
    }

    /// Runs the leading throttle check synchronously before the extension callback
    /// returns so isolated milestones are never dropped if iOS suspends the
    /// extension early, and schedules a short trailing coalesced check so rapid
    /// catch-up bursts collapse into at most one leading + one final reload.
    private func requestThrottledWidgetReload(
        now: Date,
        totalMinutes: Int,
        scheduleTrailingCoalesce: Bool
    ) {
        reloadQueue.sync {
            self.pendingTrailingReload?.cancel()
            self.pendingTrailingReload = nil

            if WidgetReloadThrottle.shouldReload(now: now, totalMinutes: totalMinutes) {
                WidgetCenter.shared.reloadAllTimelines()
                return
            }

            guard scheduleTrailingCoalesce else { return }
            let workItem = DispatchWorkItem { [weak self] in
                guard self != nil else { return }
                let settleNow = Date()
                let latest = ScreenTimeMonitorBridge.loadLog()
                let latestTotal = (latest?.totalWorkMinutes ?? 0) + (latest?.totalRelaxMinutes ?? 0)
                if WidgetReloadThrottle.shouldReload(now: settleNow, totalMinutes: latestTotal) {
                    WidgetCenter.shared.reloadAllTimelines()
                }
            }
            self.pendingTrailingReload = workItem
            self.reloadQueue.asyncAfter(deadline: .now() + self.trailingCoalesceDelay, execute: workItem)
        }
    }
}
