import SwiftUI
#if canImport(FamilyControls) && os(iOS)
import DeviceActivity
import _DeviceActivity_SwiftUI
#endif

public struct OverviewScreen: View {
    @EnvironmentObject private var store: AppDataStore

    public var onOpenAppClassification: () -> Void
    public var onOpenGoals: () -> Void
    public var onOpenManualAdjustments: () -> Void
    public var onOpenPermissionsInfo: () -> Void

    public init(
        onOpenAppClassification: @escaping () -> Void,
        onOpenGoals: @escaping () -> Void,
        onOpenManualAdjustments: @escaping () -> Void,
        onOpenPermissionsInfo: @escaping () -> Void
    ) {
        self.onOpenAppClassification = onOpenAppClassification
        self.onOpenGoals = onOpenGoals
        self.onOpenManualAdjustments = onOpenManualAdjustments
        self.onOpenPermissionsInfo = onOpenPermissionsInfo
    }

    private var formattedTodayDate: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .full
        formatter.timeStyle = .none
        return formatter.string(from: Date())
    }

    public var body: some View {
        let report = store.todayReport()

        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: BrandTheme.spacingLG) {
                // Screen Title & Action Header
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Today.")
                            .font(BrandTheme.displayFont(size: 38, weight: .bold))
                            .foregroundStyle(BrandTheme.textPrimary)
                            .accessibilityAddTraits(.isHeader)

                        Text(formattedTodayDate)
                            .font(BrandTheme.displayFont(size: 14, weight: .regular))
                            .foregroundStyle(BrandTheme.textSecondary)
                    }

                    Spacer()

                    HStack(spacing: 8) {
                        Button {
                            onOpenManualAdjustments()
                        } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(BrandTheme.textPrimary)
                                .frame(width: 38, height: 38)
                        }
                        .buttonStyle(.plain)
                        .selectiveGlass(in: Circle())
                        .accessibilityLabel("Add manual adjustment")
                    }
                }
                .padding(.top, 4)

                // Hero Work : Relax Ratio Card
                RatioHeroCard(
                    report: report,
                    onTapAddAdjustment: onOpenManualAdjustments
                )

                // Unclassified Time Notice (minimal)
                if report.totalUnclassifiedMinutes > 0 {
                    unclassifiedNoticeCard(minutes: report.totalUnclassifiedMinutes)
                }

                // Goal Progress Card (Primary Goal)
                if let primaryGoal = report.goalEvaluations.first {
                    GoalProgressCard(
                        evaluations: [primaryGoal],
                        onManageGoals: onOpenGoals
                    )
                }

                // Hourly Split Chart (with direct interactive touch scrubbing)
                InteractiveSplitChart(
                    title: "Hourly Activity",
                    subtitle: "Touch and drag along chart to inspect hours",
                    points: report.seriesPoints,
                    style: Binding(
                        get: { store.preferences.preferredChartStyle },
                        set: { newVal in
                            store.preferences.preferredChartStyle = newVal
                            store.persistAndSync()
                        }
                    )
                )

                // Quick Navigation Cards
                HStack(spacing: BrandTheme.spacingMD) {
                    Button(action: onOpenAppClassification) {
                        HStack(spacing: 12) {
                            Image(systemName: "square.grid.2x2.fill")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(BrandTheme.workGreen)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("App Categories")
                                    .font(BrandTheme.captionFont(size: 13, weight: .semibold))
                                    .foregroundStyle(BrandTheme.textPrimary)
                                Text("\(store.classifications.count) classified")
                                    .font(BrandTheme.captionFont(size: 11, weight: .regular))
                                    .foregroundStyle(BrandTheme.textSecondary)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(BrandTheme.textSecondary)
                        }
                        .graphiteCard(padding: 14, cornerRadius: 16)
                    }
                    .buttonStyle(.plain)

                    Button(action: onOpenGoals) {
                        HStack(spacing: 12) {
                            Image(systemName: "target")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(BrandTheme.workGreen)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Daily Goals")
                                    .font(BrandTheme.captionFont(size: 13, weight: .semibold))
                                    .foregroundStyle(BrandTheme.textPrimary)
                                Text("\(store.goals.filter(\.isActive).count) active")
                                    .font(BrandTheme.captionFont(size: 11, weight: .regular))
                                    .foregroundStyle(BrandTheme.textSecondary)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(BrandTheme.textSecondary)
                        }
                        .graphiteCard(padding: 14, cornerRadius: 16)
                    }
                    .buttonStyle(.plain)
                }

                Spacer(minLength: 96)
            }
            .padding(.horizontal, BrandTheme.screenGutter)
            .padding(.top, BrandTheme.spacingMD)
        }
        .background(BrandTheme.canvasMidnight.ignoresSafeArea())
        .refreshable {
            await store.refreshActivityData()
        }
    }

    private func unclassifiedNoticeCard(minutes: Int) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: AppCategoryClass.unclassified.symbolName)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(BrandTheme.relaxNeutral)
                .frame(width: 32, height: 32)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(BrandTheme.raisedSurface)
                )

            VStack(alignment: .leading, spacing: 2) {
                Text("\(DurationFormatting.accessibleDuration(minutes: minutes).capitalized) unclassified")
                    .font(BrandTheme.captionFont(size: 13, weight: .semibold))
                    .foregroundStyle(BrandTheme.textPrimary)
                Text("Tap to assign to Work, Relax, or Excluded.")
                    .font(BrandTheme.captionFont(size: 11, weight: .regular))
                    .foregroundStyle(BrandTheme.textSecondary)
            }

            Spacer(minLength: 4)

            Button {
                onOpenAppClassification()
            } label: {
                Text("Classify")
                    .font(BrandTheme.captionFont(size: 12, weight: .bold))
                    .foregroundStyle(BrandTheme.midnightFixed)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(BrandTheme.workGreen))
            }
            .buttonStyle(.plain)
        }
        .graphiteCard(padding: 12, cornerRadius: 16)
    }
}
