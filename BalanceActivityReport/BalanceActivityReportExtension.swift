import DeviceActivity
import ExtensionKit
import SwiftUI

@main
struct BalanceActivityReportExtension: DeviceActivityReportExtension {
    var body: some DeviceActivityReportScene {
        DailyBalanceReportScene(
            context: .dailyRatioOverview,
            isFullReport: false
        ) { configuration in
            DailyBalanceReportView(configuration: configuration)
        }

        DailyBalanceReportScene(
            context: .dailyFullReport,
            isFullReport: true
        ) { configuration in
            DailyBalanceReportView(configuration: configuration)
        }

        // The pinned dial card alone. It has no sheet, so one context serves
        // both bar layouts.
        DailyBalanceReportScene(
            context: .dailyDial,
            isFullReport: false,
            isDialOnly: true
        ) { configuration in
            DailyBalanceReportView(configuration: configuration)
        }

        // Same reports where no floating tab bar covers the sheet's bottom:
        // the card runs flush to the bottom, with no empty strip for the bar.
        DailyBalanceReportScene(
            context: .dailyRatioOverviewFlush,
            isFullReport: false,
            sheetIsFlushWithBottom: true
        ) { configuration in
            DailyBalanceReportView(configuration: configuration)
        }

        DailyBalanceReportScene(
            context: .dailyFullReportFlush,
            isFullReport: true,
            sheetIsFlushWithBottom: true
        ) { configuration in
            DailyBalanceReportView(configuration: configuration)
        }

        AppClassesReportScene(context: .appClasses) { configuration in
            AppClassesReportView(configuration: configuration)
        }

        TrendsDistributionReportScene(
            context: .trendsDistribution,
            fixedRole: nil,
            isExpanded: false
        ) { configuration in
            TrendsDistributionReportView(configuration: configuration)
        }

        TrendsDistributionReportScene(
            context: .trendsWorkDistribution,
            fixedRole: .work,
            isExpanded: false
        ) { configuration in
            TrendsDistributionReportView(configuration: configuration)
        }

        TrendsDistributionReportScene(
            context: .trendsRelaxDistribution,
            fixedRole: .relax,
            isExpanded: false
        ) { configuration in
            TrendsDistributionReportView(configuration: configuration)
        }

        TrendsDistributionReportScene(
            context: .trendsDistributionFull,
            fixedRole: nil,
            isExpanded: true
        ) { configuration in
            TrendsDistributionReportView(configuration: configuration)
        }
    }
}
