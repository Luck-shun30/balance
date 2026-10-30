import SwiftUI
#if canImport(FamilyControls) && os(iOS)
import FamilyControls
#endif

public struct OnboardingFlowView: View {
    @EnvironmentObject private var store: AppDataStore
    @EnvironmentObject private var screenTimeService: ScreenTimeAuthorizationService

    @State private var step: Int = 1
    @State private var isAuthorizing: Bool = false

    public init() {}

    public var body: some View {
        ZStack {
            BrandTheme.canvasMidnight
                .ignoresSafeArea()

            VStack(spacing: 0) {
                // Top subtle step indicator
                HStack {
                    Text("Balance")
                        .font(BrandTheme.displayFont(size: 16, weight: .semibold))
                        .foregroundStyle(BrandTheme.textSecondary)

                    Spacer()

                    Text(step == 1 ? "1 of 2" : "2 of 2")
                        .font(BrandTheme.captionFont(size: 13, weight: .medium).monospacedDigit())
                        .foregroundStyle(BrandTheme.textSecondary)
                }
                .padding(.horizontal, BrandTheme.screenGutter)
                .padding(.top, BrandTheme.spacingMD)
                .padding(.bottom, BrandTheme.spacingSM)

                // Step indicator bar
                GeometryReader { geo in
                    let totalWidth = geo.size.width
                    let fraction = step == 1 ? 0.5 : 1.0
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(BrandTheme.divider)
                            .frame(width: totalWidth, height: 3)
                        Capsule()
                            .fill(BrandTheme.workGreen)
                            .frame(width: totalWidth * fraction, height: 3)
                            .animation(.spring(response: 0.35, dampingFraction: 0.75), value: step)
                    }
                }
                .frame(height: 3)
                .padding(.horizontal, BrandTheme.screenGutter)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: BrandTheme.spacingXL) {
                        if step == 1 {
                            welcomeView
                                .transition(.opacity.combined(with: .move(edge: .leading)))
                        } else {
                            screenTimePermissionView
                                .transition(.opacity.combined(with: .move(edge: .trailing)))
                        }
                    }
                    .padding(.horizontal, BrandTheme.screenGutter)
                    .padding(.top, BrandTheme.spacingXL)
                    .padding(.bottom, BrandTheme.spacingLG)
                }

                bottomActionBar
                    .padding(.horizontal, BrandTheme.screenGutter)
                    .padding(.vertical, BrandTheme.spacingMD)
                    .background(
                        BrandTheme.canvasMidnight
                            .overlay(alignment: .top) {
                                Rectangle().fill(BrandTheme.divider).frame(height: 0.5)
                            }
                    )
            }
        }
    }

    // MARK: - Step 1: Atoms-inspired Welcome

    private var welcomeView: some View {
        VStack(alignment: .leading, spacing: BrandTheme.spacingXL) {
            // Icon glyph
            ZStack {
                Circle()
                    .fill(BrandTheme.surfaceGraphite)
                    .frame(width: 54, height: 54)
                Circle()
                    .strokeBorder(BrandTheme.divider, lineWidth: 1)
                    .frame(width: 54, height: 54)
                Image(systemName: "circle.circle.fill")
                    .font(.system(size: 24, weight: .medium))
                    .foregroundStyle(BrandTheme.workGreen)
            }
            .padding(.top, 4)

            // Serif Typography
            VStack(alignment: .leading, spacing: 10) {
                Text("Balance.")
                    .font(BrandTheme.displayFont(size: 44, weight: .bold))
                    .foregroundStyle(BrandTheme.textPrimary)

                Text("A quiet, private record of your daily focus and rest.")
                    .font(BrandTheme.displayFont(size: 20, weight: .regular))
                    .foregroundStyle(BrandTheme.textSecondary)
                    .lineSpacing(4)
            }

            // Minimalist Ratio Card
            VStack(alignment: .leading, spacing: BrandTheme.spacingMD) {
                HStack {
                    Text("DAILY RATIO")
                        .font(BrandTheme.captionFont(size: 11, weight: .semibold))
                        .tracking(1.2)
                        .foregroundStyle(BrandTheme.textSecondary)

                    Spacer()

                    Image(systemName: "sparkle")
                        .font(.caption2)
                        .foregroundStyle(BrandTheme.workGreen)
                }

                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("2.5 : 1")
                        .font(BrandTheme.roundedMetricFont(size: 46, weight: .bold))
                        .foregroundStyle(BrandTheme.textPrimary)

                    Text("Work to Relax")
                        .font(BrandTheme.captionFont(size: 13, weight: .medium))
                        .foregroundStyle(BrandTheme.textSecondary)
                }

                TwoColorBalanceBar(workMinutes: 150, relaxMinutes: 60)

                HStack(spacing: BrandTheme.spacingMD) {
                    Label("2h 30m Work", systemImage: "briefcase.fill")
                        .font(BrandTheme.captionFont(size: 12, weight: .semibold).monospacedDigit())
                        .foregroundStyle(BrandTheme.workGreen)
                    Spacer()
                    Label("1h 0m Relax", systemImage: "cup.and.saucer.fill")
                        .font(BrandTheme.captionFont(size: 12, weight: .semibold).monospacedDigit())
                        .foregroundStyle(BrandTheme.relaxNeutral)
                }
            }
            .graphiteCard(padding: 20, cornerRadius: 22)

            // Minimalist Privacy Points
            VStack(alignment: .leading, spacing: 14) {
                minimalFeatureRow(
                    symbol: "lock.shield",
                    title: "On-device & account-free",
                    subtitle: "Calculated entirely on this iPhone. No accounts, cloud tracking, or social feeds."
                )
                minimalFeatureRow(
                    symbol: "slider.horizontal.3",
                    title: "Custom classifications",
                    subtitle: "Assign apps to Work, Relax, or Excluded—and make manual adjustments anytime."
                )
            }
            .padding(.top, 4)
        }
    }

    // MARK: - Step 2: Screen Time Authorization

    private var screenTimePermissionView: some View {
        VStack(alignment: .leading, spacing: BrandTheme.spacingXL) {
            ZStack {
                Circle()
                    .fill(BrandTheme.surfaceGraphite)
                    .frame(width: 54, height: 54)
                Circle()
                    .strokeBorder(BrandTheme.divider, lineWidth: 1)
                    .frame(width: 54, height: 54)
                Image(systemName: "hourglass")
                    .font(.system(size: 24, weight: .medium))
                    .foregroundStyle(BrandTheme.workGreen)
            }
            .padding(.top, 4)

            VStack(alignment: .leading, spacing: 10) {
                Text("Connect Screen Time.")
                    .font(BrandTheme.displayFont(size: 38, weight: .bold))
                    .foregroundStyle(BrandTheme.textPrimary)

                Text("Balance reads local usage to measure your work and relax rhythm. No activity data ever leaves your iPhone.")
                    .font(BrandTheme.displayFont(size: 18, weight: .regular))
                    .foregroundStyle(BrandTheme.textSecondary)
                    .lineSpacing(3)
            }

            VStack(alignment: .leading, spacing: 14) {
                minimalFeatureRow(
                    symbol: "eye.slash.fill",
                    title: "Read-only summary",
                    subtitle: "Apple delivers aggregated duration snapshots. Balance cannot see messages, browsing, or personal content."
                )
                minimalFeatureRow(
                    symbol: "hand.raised.slash.fill",
                    title: "Never blocks your phone",
                    subtitle: "Balance is an observational mirror for your habits. It never shields apps, limits phone use, or interrupts you."
                )
                minimalFeatureRow(
                    symbol: "internaldrive.fill",
                    title: "100% Private & Local",
                    subtitle: "All calculations run on your device. Zero servers, zero telemetry export."
                )
            }
            .graphiteCard(padding: 20, cornerRadius: 22)
        }
    }

    private func minimalFeatureRow(symbol: String, title: String, subtitle: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(BrandTheme.workGreen)
                .frame(width: 32, height: 32)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(BrandTheme.raisedSurface)
                )

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(BrandTheme.captionFont(size: 14, weight: .semibold))
                    .foregroundStyle(BrandTheme.textPrimary)
                Text(subtitle)
                    .font(BrandTheme.captionFont(size: 12, weight: .regular))
                    .foregroundStyle(BrandTheme.textSecondary)
                    .lineSpacing(2)
            }
        }
    }

    // MARK: - Bottom Actions

    private var bottomActionBar: some View {
        VStack(spacing: 12) {
            if step == 1 {
                Button {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
                        step = 2
                    }
                    store.triggerHaptic(.selection)
                } label: {
                    Text("Get Started")
                        .font(BrandTheme.displayFont(size: 17, weight: .bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .foregroundStyle(BrandTheme.midnightFixed)
                        .background(
                            RoundedRectangle(cornerRadius: BrandTheme.controlCornerRadius, style: .continuous)
                                .fill(BrandTheme.workGreen)
                                .shadow(color: BrandTheme.workGreen.opacity(0.35), radius: 12, x: 0, y: 5)
                        )
                }
                .buttonStyle(.plain)
            } else {
                Button {
                    Task {
                        isAuthorizing = true
                        await screenTimeService.requestIndividualAuthorization(store: store)
                        isAuthorizing = false
                        store.completeOnboarding(withDataSource: .liveScreenTime)
                    }
                } label: {
                    HStack(spacing: 8) {
                        if isAuthorizing {
                            ProgressView()
                                .tint(BrandTheme.midnightFixed)
                        } else {
                            Image(systemName: "checkmark.shield.fill")
                        }
                        Text("Connect Screen Time")
                            .font(BrandTheme.displayFont(size: 17, weight: .bold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .foregroundStyle(BrandTheme.midnightFixed)
                    .background(
                        RoundedRectangle(cornerRadius: BrandTheme.controlCornerRadius, style: .continuous)
                            .fill(BrandTheme.workGreen)
                            .shadow(color: BrandTheme.workGreen.opacity(0.35), radius: 12, x: 0, y: 5)
                    )
                }
                .buttonStyle(.plain)

                Button {
                    store.completeOnboarding(withDataSource: .liveScreenTime)
                } label: {
                    Text("Continue Without Connecting")
                        .font(BrandTheme.captionFont(size: 13, weight: .medium))
                        .foregroundStyle(BrandTheme.textSecondary)
                        .padding(.vertical, 4)
                }
                .buttonStyle(.plain)
            }
        }
    }
}
