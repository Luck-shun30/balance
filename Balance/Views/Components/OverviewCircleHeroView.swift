import SwiftUI

public struct OverviewCircleHeroView: View {
    @Environment(\.colorScheme) private var colorScheme
    public let report: PeriodReportSummary
    public var onTapAddAdjustment: (() -> Void)?

    public init(report: PeriodReportSummary, onTapAddAdjustment: (() -> Void)? = nil) {
        self.report = report
        self.onTapAddAdjustment = onTapAddAdjustment
    }

    private var workMinutes: Int { report.totalWorkMinutes }
    private var relaxMinutes: Int { report.totalRelaxMinutes }
    private var totalMinutes: Int { workMinutes + relaxMinutes }

    private var workFraction: Double {
        guard totalMinutes > 0 else { return 0.5 }
        return Double(workMinutes) / Double(totalMinutes)
    }

    private var soFarPillTextColor: Color {
        colorScheme == .dark
            ? Color(red: 74.0 / 255.0, green: 222.0 / 255.0, blue: 128.0 / 255.0)
            : Color(red: 10.0 / 255.0, green: 50.0 / 255.0, blue: 25.0 / 255.0)
    }

    private var soFarPillBgColor: Color {
        colorScheme == .dark
            ? Color(red: 18.0 / 255.0, green: 45.0 / 255.0, blue: 28.0 / 255.0)
            : Color(red: 220.0 / 255.0, green: 252.0 / 255.0, blue: 231.0 / 255.0)
    }

    private var soFarPillBorderColor: Color {
        colorScheme == .dark
            ? Color(red: 74.0 / 255.0, green: 222.0 / 255.0, blue: 128.0 / 255.0, opacity: 0.6)
            : Color.black
    }

    public var body: some View {
        // MARK: - Central Circle with Flanking Work & Relax Metrics
        HStack(alignment: .center, spacing: 12) {
            // Left Flanking Stat: Work
            VStack(spacing: 4) {
                Text(DurationFormatting.shortHoursMinutes(minutes: workMinutes))
                    .font(BrandTheme.roundedMetricFont(size: 24, weight: .bold))
                    .foregroundStyle(BrandTheme.textPrimary)
                    .minimumScaleFactor(0.8)
                    .lineLimit(1)
                Text("WORK")
                    .font(BrandTheme.displayFont(size: 12, weight: .bold))
                    .tracking(1.0)
                    .foregroundStyle(BrandTheme.workGreen)
            }
            .frame(maxWidth: .infinity)

            // Center Ring with Ratio
            ZStack {
                // Outer decorative rim
                Circle()
                    .strokeBorder(colorScheme == .dark ? Color.white.opacity(0.18) : Color.black, lineWidth: 2.2)
                    .frame(width: 176, height: 176)

                // Track
                Circle()
                    .stroke(BrandTheme.divider, lineWidth: 9)
                    .frame(width: 154, height: 154)

                // Work Progress Arc
                Circle()
                    .trim(from: 0, to: CGFloat(workFraction))
                    .stroke(
                        BrandTheme.workGreen,
                        style: StrokeStyle(lineWidth: 9, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .frame(width: 154, height: 154)
                    .animation(.spring(response: 0.5, dampingFraction: 0.75), value: workFraction)

                // Inside Content
                VStack(spacing: 3) {
                    Text(report.ratioDisplay)
                        .font(BrandTheme.roundedMetricFont(size: 40, weight: .bold))
                        .foregroundStyle(BrandTheme.textPrimary)
                        .minimumScaleFactor(0.8)
                        .lineLimit(1)

                    Text("WORK : RELAX")
                        .font(BrandTheme.displayFont(size: 11, weight: .bold))
                        .tracking(0.8)
                        .foregroundStyle(BrandTheme.textSecondary)

                    if report.includesPartialToday {
                        Text("SO FAR")
                            .font(BrandTheme.captionFont(size: 10, weight: .bold))
                            .foregroundStyle(soFarPillTextColor)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(soFarPillBgColor))
                            .overlay(Capsule().strokeBorder(soFarPillBorderColor, lineWidth: 1.0))
                            .padding(.top, 2)
                    }
                }
            }
            .frame(width: 180, height: 180)

            // Right Flanking Stat: Relax
            VStack(spacing: 4) {
                Text(DurationFormatting.shortHoursMinutes(minutes: relaxMinutes))
                    .font(BrandTheme.roundedMetricFont(size: 24, weight: .bold))
                    .foregroundStyle(BrandTheme.textPrimary)
                    .minimumScaleFactor(0.8)
                    .lineLimit(1)
                Text("RELAX")
                    .font(BrandTheme.displayFont(size: 12, weight: .bold))
                    .tracking(1.0)
                    .foregroundStyle(BrandTheme.relaxNeutral)
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.top, 6)
    }
}
