import SwiftUI
#if canImport(DeviceActivity) && os(iOS)
import DeviceActivity
import ManagedSettings
#if canImport(_DeviceActivity_SwiftUI)
import _DeviceActivity_SwiftUI
#endif

public struct DailyRatioReportSummary: Sendable {
    public let totalDurationSeconds: Int
    public let segmentCount: Int
    public let appCount: Int

    public init(totalDurationSeconds: Int = 0, segmentCount: Int = 0, appCount: Int = 0) {
        self.totalDurationSeconds = totalDurationSeconds
        self.segmentCount = segmentCount
        self.appCount = appCount
    }
}

#if DEVICE_ACTIVITY_REPORT_EXTENSION
public struct DailyRatioReportScene: DeviceActivityReportScene {
    public let context: DeviceActivityReport.Context = .init("com.projectstreak.workrelaxratio.dailyOverview")
    public let content: (DailyRatioReportSummary) -> DailyRatioReportView

    public init(@ViewBuilder content: @escaping (DailyRatioReportSummary) -> DailyRatioReportView) {
        self.content = content
    }

    public func makeConfiguration(
        representing data: DeviceActivityResults<DeviceActivityData>
    ) async -> DailyRatioReportSummary {
        var totalSeconds = 0
        var segments = 0
        var apps = 0

        for await datum in data {
            for await segment in datum.activitySegments {
                segments += 1
                totalSeconds += Int(segment.totalActivityDuration)
                for await category in segment.categories {
                    for await _ in category.applications {
                        apps += 1
                    }
                }
            }
        }

        return DailyRatioReportSummary(
            totalDurationSeconds: totalSeconds,
            segmentCount: segments,
            appCount: apps
        )
    }
}
#endif

public struct DailyRatioReportView: View {
    public let summary: DailyRatioReportSummary

    public init(summary: DailyRatioReportSummary) {
        self.summary = summary
    }

    public var body: some View {
        let totalMins = Int((Double(summary.totalDurationSeconds) / 60.0).rounded())
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("DeviceActivity Report Snapshot")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                Text("Total observed screen time: \(totalMins / 60)h \(totalMins % 60)m across \(summary.appCount) app entries (\(summary.segmentCount) segment(s)).")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(12)
    }
}
#endif
