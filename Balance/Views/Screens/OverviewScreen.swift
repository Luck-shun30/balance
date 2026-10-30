import SwiftUI
#if canImport(FamilyControls) && os(iOS)
import DeviceActivity
import _DeviceActivity_SwiftUI
#endif

public struct OverviewScreen: View {
    @EnvironmentObject private var store: AppDataStore
    @EnvironmentObject private var screenTimeService: ScreenTimeAuthorizationService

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

    private var formattedDateBanner: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE, MMM d"
        return formatter.string(from: Date()).uppercased()
    }

    public var body: some View {
        let report = store.todayReport()

        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: BrandTheme.spacingLG) {
                // MARK: - Header
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Balance.")
                            .font(BrandTheme.displayFont(size: 38, weight: .bold))
                            .foregroundStyle(BrandTheme.textPrimary)
                            .accessibilityAddTraits(.isHeader)

                        Text("Daily Work to Relax Rhythm")
                            .font(BrandTheme.displayFont(size: 14, weight: .regular))
                            .foregroundStyle(BrandTheme.textSecondary)
                    }

                    Spacer()

                    HStack(spacing: 8) {
                        Button {
                            onOpenManualAdjustments()
                        } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(BrandTheme.inkBlack)
                                .frame(width: 40, height: 40)
                                .background(Circle().fill(Color.white))
                                .overlay(Circle().strokeBorder(Color.black, lineWidth: 1.8))
                                .background(Circle().fill(BrandTheme.shadowMint).offset(x: 2.5, y: 2.5))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Add manual adjustment")
                    }
                }
                .padding(.top, 4)

                // MARK: - Native Screen Time Permission Alert (Direct Tap-to-Allow)
                if store.permissionState != .authorized {
                    screenTimePromptCard
                }

                // MARK: - Lifesum Circle & Macro Breakdown (image copy 6.png)
                OverviewCircleHeroView(
                    report: report,
                    onTapAddAdjustment: onOpenManualAdjustments
                )

                // MARK: - Date Navigator Row (< TODAY, OCT 30 >)
                dateNavigatorRow

                // MARK: - Today's Chart (replaces Lifesum day rating with interactive hourly chart)
                InteractiveSplitChart(
                    title: "Today's Rhythm",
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

                // MARK: - Comic Activities Cards (from image copy 2.png)
                VStack(spacing: BrandTheme.spacingMD) {
                    // Work Activity Card
                    comicActivityCard(
                        title: "Work & Focus",
                        subtitle: "Recorded so far today",
                        durationText: DurationFormatting.shortHoursMinutes(minutes: report.totalWorkMinutes),
                        symbol: "briefcase.fill",
                        color: BrandTheme.workGreen,
                        offsetColor: BrandTheme.shadowMint
                    )

                    // Relax Activity Card
                    comicActivityCard(
                        title: "Relax & Rest",
                        subtitle: "Recorded so far today",
                        durationText: DurationFormatting.shortHoursMinutes(minutes: report.totalRelaxMinutes),
                        symbol: "cup.and.saucer.fill",
                        color: BrandTheme.relaxNeutral,
                        offsetColor: BrandTheme.shadowPeach
                    )
                }

                // MARK: - Interactive 3D Tilting Goal Cards
                if let primaryGoal = report.goalEvaluations.first {
                    GoalProgressCard(
                        evaluations: [primaryGoal],
                        onManageGoals: onOpenGoals
                    )
                } else {
                    GoalProgressCard(
                        evaluations: [],
                        onManageGoals: onOpenGoals
                    )
                }

                // MARK: - Stoic Reflection Quote Card (from image copy 4.png)
                stoicQuoteCard

                // MARK: - Unclassified Notice
                if report.totalUnclassifiedMinutes > 0 {
                    unclassifiedNoticeCard(minutes: report.totalUnclassifiedMinutes)
                }

                // MARK: - Quick Navigation Cards
                HStack(spacing: BrandTheme.spacingMD) {
                    Button(action: onOpenAppClassification) {
                        HStack(spacing: 12) {
                            Image(systemName: "square.grid.2x2.fill")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(BrandTheme.workGreen)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("App Categories")
                                    .font(BrandTheme.displayFont(size: 14, weight: .bold))
                                    .foregroundStyle(BrandTheme.textPrimary)
                                Text("\(store.classifications.count) classified")
                                    .font(BrandTheme.captionFont(size: 11, weight: .regular))
                                    .foregroundStyle(BrandTheme.textSecondary)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(BrandTheme.textSecondary)
                        }
                        .neoBrutalCard(offsetColor: BrandTheme.shadowBlack, padding: 14, cornerRadius: 16, offsetX: 2.5, offsetY: 2.5)
                    }
                    .buttonStyle(.plain)

                    Button(action: onOpenGoals) {
                        HStack(spacing: 12) {
                            Image(systemName: "target")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(BrandTheme.workGreen)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Daily Goals")
                                    .font(BrandTheme.displayFont(size: 14, weight: .bold))
                                    .foregroundStyle(BrandTheme.textPrimary)
                                Text("\(store.goals.filter(\.isActive).count) active")
                                    .font(BrandTheme.captionFont(size: 11, weight: .regular))
                                    .foregroundStyle(BrandTheme.textSecondary)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(BrandTheme.textSecondary)
                        }
                        .neoBrutalCard(offsetColor: BrandTheme.shadowBlack, padding: 14, cornerRadius: 16, offsetX: 2.5, offsetY: 2.5)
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

    // MARK: - Screen Time Direct Authorization Card

    private var screenTimePromptCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "hourglass.badge.plus")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(BrandTheme.workGreen)
                Text("Screen Time Access")
                    .font(BrandTheme.displayFont(size: 16, weight: .bold))
                    .foregroundStyle(BrandTheme.textPrimary)
                Spacer()
            }

            Text("Connect Screen Time to automatically calculate your daily work and relax ratio. Zero accounts, 100% on-device.")
                .font(BrandTheme.captionFont(size: 12, weight: .regular))
                .foregroundStyle(BrandTheme.textSecondary)

            Button {
                Task {
                    await screenTimeService.requestIndividualAuthorization(store: store)
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.shield.fill")
                        .font(.system(size: 13, weight: .bold))
                    Text("Allow Screen Time Access")
                        .font(BrandTheme.displayFont(size: 13, weight: .bold))
                }
                .foregroundStyle(BrandTheme.inkBlack)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(Capsule().fill(BrandTheme.workGreen))
                .overlay(Capsule().strokeBorder(Color.black, lineWidth: 1.5))
            }
            .buttonStyle(.plain)
        }
        .neoBrutalCard(offsetColor: BrandTheme.shadowYellow, padding: 14, cornerRadius: 18, offsetX: 3.0, offsetY: 3.0)
    }

    // MARK: - Date Navigator (< TODAY, OCT 30 >)

    private var dateNavigatorRow: some View {
        HStack {
            Button {
                // date navigation action
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(BrandTheme.inkBlack)
                    .frame(width: 32, height: 32)
                    .background(Circle().fill(Color.white))
                    .overlay(Circle().strokeBorder(Color.black, lineWidth: 1.5))
            }
            .buttonStyle(.plain)

            Spacer()

            HStack(spacing: 6) {
                Image(systemName: "calendar")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(BrandTheme.textSecondary)
                Text(formattedDateBanner)
                    .font(BrandTheme.displayFont(size: 12, weight: .bold))
                    .tracking(0.6)
                    .foregroundStyle(BrandTheme.textPrimary)
            }

            Spacer()

            Button {
                // date navigation action
            } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(BrandTheme.inkBlack)
                    .frame(width: 32, height: 32)
                    .background(Circle().fill(Color.white))
                    .overlay(Circle().strokeBorder(Color.black, lineWidth: 1.5))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 4)
    }

    // MARK: - Comic Activity Card (from image copy 2.png)

    private func comicActivityCard(
        title: String,
        subtitle: String,
        durationText: String,
        symbol: String,
        color: Color,
        offsetColor: Color
    ) -> some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(Color.white)
                    .frame(width: 44, height: 44)
                    .overlay(Circle().strokeBorder(Color.black, lineWidth: 1.5))
                Image(systemName: symbol)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(color)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(BrandTheme.displayFont(size: 17, weight: .bold))
                    .foregroundStyle(BrandTheme.textPrimary)
                Text(subtitle)
                    .font(BrandTheme.captionFont(size: 12, weight: .regular))
                    .foregroundStyle(BrandTheme.textSecondary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text(durationText)
                    .font(BrandTheme.roundedMetricFont(size: 18, weight: .bold))
                    .foregroundStyle(BrandTheme.textPrimary)
                Text("Today")
                    .font(BrandTheme.captionFont(size: 11, weight: .medium))
                    .foregroundStyle(BrandTheme.textSecondary)
            }
        }
        .neoBrutalCard(offsetColor: offsetColor, padding: 14, cornerRadius: 20, offsetX: 3.5, offsetY: 3.5)
    }

    // MARK: - Stoic Quote Card (from image copy 4.png)

    private var stoicQuoteCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "quote.opening")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(BrandTheme.workGreen)
                Text("DAILY REFLECTION")
                    .font(BrandTheme.displayFont(size: 10, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(BrandTheme.textSecondary)
            }

            Text("“The happiness of your life depends upon the quality of your thoughts.”")
                .font(BrandTheme.formalFont(size: 15, weight: .regular))
                .foregroundStyle(BrandTheme.textPrimary)
                .lineSpacing(3)

            Text("— Marcus Aurelius, Meditations")
                .font(BrandTheme.displayFont(size: 12, weight: .bold))
                .foregroundStyle(BrandTheme.textSecondary)
        }
        .neoBrutalCard(offsetColor: BrandTheme.shadowPurple, padding: 14, cornerRadius: 18, offsetX: 3.0, offsetY: 3.0)
    }

    private func unclassifiedNoticeCard(minutes: Int) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: AppCategoryClass.unclassified.symbolName)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(BrandTheme.relaxNeutral)
                .frame(width: 34, height: 34)
                .background(Circle().fill(Color.white))
                .overlay(Circle().strokeBorder(Color.black, lineWidth: 1.5))

            VStack(alignment: .leading, spacing: 2) {
                Text("\(DurationFormatting.accessibleDuration(minutes: minutes).capitalized) unclassified")
                    .font(BrandTheme.displayFont(size: 13, weight: .bold))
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
                    .foregroundStyle(BrandTheme.inkBlack)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(BrandTheme.workGreen))
                    .overlay(Capsule().strokeBorder(Color.black, lineWidth: 1.5))
            }
            .buttonStyle(.plain)
        }
        .neoBrutalCard(offsetColor: BrandTheme.shadowBlack, padding: 12, cornerRadius: 16, offsetX: 2.5, offsetY: 2.5)
    }
}
