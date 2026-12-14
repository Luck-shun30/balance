import SwiftUI

public struct OverviewCircleHeroView: View {
    @Environment(\.colorScheme) private var colorScheme
    public let report: PeriodReportSummary
    public var onTapAddAdjustment: (() -> Void)?

    @State private var isScrubbing: Bool = false
    @State private var scrubAngleDegrees: Double = 0.0
    @State private var lastTouchAngle: Double? = nil
    @State private var lastHapticDetent: Int = 0

    public init(report: PeriodReportSummary, onTapAddAdjustment: (() -> Void)? = nil) {
        self.report = report
        self.onTapAddAdjustment = onTapAddAdjustment
    }

    private var workMinutes: Int { report.totalWorkMinutes }
    private var relaxMinutes: Int { report.totalRelaxMinutes }
    private var totalMinutes: Int { workMinutes + relaxMinutes }

    /// Starting initial point at 12 o'clock (0°) is exactly a 1.0 : 1 ratio (Equilibrium).
    /// Clockwise (> 0) means Work > Relax (Ratio > 1.0), highlighted in GREEN.
    /// Anti-clockwise (< 0) means Relax > Work (Decimal ratio < 1.0), highlighted in RED.
    private var naturalReportDegrees: Double {
        let total = workMinutes + relaxMinutes
        guard total > 0 else { return 0.0 } // 12 o'clock origin: 1.0 : 1 ratio

        if workMinutes >= relaxMinutes {
            // Work time is greater than relax time -> Ratio >= 1.0 (Clockwise, Green)
            let ratio = Double(workMinutes) / Double(max(1, relaxMinutes))
            // Maps ratio 1.0 -> 0°, 2.0 -> 80°, 3.0 -> 160°, 4.0 -> 240°, 5.0+ -> 320°
            return min(330.0, max(0.0, (ratio - 1.0) * 80.0))
        } else {
            // Relax time is greater than work time -> Decimal Ratio < 1.0 (Anti-clockwise, Red)
            let decimalRatio = Double(workMinutes) / Double(max(1, relaxMinutes))
            // Maps decimal ratio 1.0 -> 0°, 0.8 -> -60°, 0.5 -> -150°, 0.2 -> -240°, 0.0 -> -300°
            return -min(300.0, max(0.0, (1.0 - decimalRatio) * 300.0))
        }
    }

    private var currentAngleDegrees: Double {
        isScrubbing ? scrubAngleDegrees : naturalReportDegrees
    }

    private var isWorkDominant: Bool {
        currentAngleDegrees >= 0
    }

    private var simulatedRatio: Double {
        if isScrubbing {
            if currentAngleDegrees >= 0 {
                return 1.0 + (currentAngleDegrees / 80.0)
            } else {
                let absDeg = abs(currentAngleDegrees)
                return max(0.0, 1.0 - (absDeg / 300.0))
            }
        }
        guard totalMinutes > 0, relaxMinutes > 0 else { return 1.0 }
        return Double(workMinutes) / Double(relaxMinutes)
    }

    private var displayRatioString: String {
        if isScrubbing {
            if currentAngleDegrees >= 0 {
                let simRatio = 1.0 + (currentAngleDegrees / 80.0)
                return String(format: "%.1f : 1", simRatio)
            } else {
                let absDeg = abs(currentAngleDegrees)
                let decimalRatio = max(0.0, 1.0 - (absDeg / 300.0))
                if decimalRatio < 0.05 {
                    return "< 0.1 : 1"
                }
                return String(format: "%.1f : 1", decimalRatio)
            }
        }
        return report.ratioDisplay
    }

    private var simulatedWorkMinutes: Int {
        if isScrubbing {
            let baseTotal = max(60, totalMinutes)
            let r = simulatedRatio
            let workFrac = r / (r + 1.0)
            return Int((Double(baseTotal) * workFrac).rounded())
        }
        return workMinutes
    }

    private var simulatedRelaxMinutes: Int {
        if isScrubbing {
            let baseTotal = max(60, totalMinutes)
            let r = simulatedRatio
            let relaxFrac = 1.0 / (r + 1.0)
            return Int((Double(baseTotal) * relaxFrac).rounded())
        }
        return relaxMinutes
    }

    public var body: some View {
        VStack(spacing: BrandTheme.spacingLG) {
            // MARK: - Bi-Directional Cyber Dial Gauge (Origin at 12 o'clock = 1.0 : 1)
            GeometryReader { geo in
                let dialCenter = CGPoint(x: geo.size.width / 2.0, y: geo.size.height / 2.0)
                let absDegrees = abs(currentAngleDegrees)
                let sweepFraction = min(0.95, max(0.015, absDegrees / 360.0))
                let activeColor = isWorkDominant ? BrandTheme.workGreen : BrandTheme.alertRed
                let radius: CGFloat = 92

                ZStack {
                    // Calibrated Outer Tick Track
                    Circle()
                        .stroke(
                            BrandTheme.divider,
                            style: StrokeStyle(lineWidth: 6, dash: [2, 6])
                        )
                        .frame(width: 210, height: 210)

                    // 12 o'clock Origin Marker (1.0 : 1 Equilibrium Notch)
                    Capsule()
                        .fill(BrandTheme.textPrimary.opacity(0.40))
                        .frame(width: 3, height: 10)
                        .offset(y: -92)

                    // Background Gauge Track
                    Circle()
                        .stroke(
                            colorScheme == .dark ? Color.white.opacity(0.06) : Color.black.opacity(0.05),
                            style: StrokeStyle(lineWidth: 12, lineCap: .round)
                        )
                        .frame(width: 184, height: 184)

                    // Active Arc: Green Clockwise for Work (> 1.0), Red Anti-Clockwise for Relax (< 1.0)
                    if isWorkDominant {
                        // Clockwise arc from 12 o'clock (-90°) in GREEN (Ratio > 1.0)
                        if absDegrees > 1.0 {
                            Circle()
                                .trim(from: 0, to: CGFloat(sweepFraction))
                                .stroke(
                                    BrandTheme.workGreen,
                                    style: StrokeStyle(lineWidth: 12, lineCap: .round)
                                )
                                .rotationEffect(.degrees(-90))
                                .frame(width: 184, height: 184)
                        }
                    } else {
                        // Counter-Clockwise arc from 12 o'clock (-90°) in RED (Decimal Ratio < 1.0)
                        if absDegrees > 1.0 {
                            Circle()
                                .trim(from: 0, to: CGFloat(sweepFraction))
                                .stroke(
                                    BrandTheme.alertRed,
                                    style: StrokeStyle(lineWidth: 12, lineCap: .round)
                                )
                                .rotationEffect(.degrees(-90))
                                .scaleEffect(x: -1, y: 1)
                                .frame(width: 184, height: 184)
                        }
                    }

                    // Reticle Pip Indicator on Arc Tip
                    let pipAngleDeg = isWorkDominant ? (-90.0 + currentAngleDegrees) : (-90.0 - absDegrees)
                    let rad = pipAngleDeg * .pi / 180.0
                    Circle()
                        .fill(Color.white)
                        .overlay(Circle().strokeBorder(activeColor, lineWidth: 2))
                        .frame(width: 14, height: 14)
                        .offset(x: radius * CGFloat(cos(rad)), y: radius * CGFloat(sin(rad)))

                    // Center Ratio Readout
                    VStack(spacing: 4) {
                        Text(displayRatioString)
                            .font(BrandTheme.roundedMetricFont(size: 50, weight: .heavy))
                            .foregroundStyle(BrandTheme.textPrimary)
                            .contentTransition(.numericText())
                            .lineLimit(1)

                        HStack(spacing: 5) {
                            Circle()
                                .fill(activeColor)
                                .frame(width: 5, height: 5)
                                .shadow(color: activeColor, radius: 4)

                            Text(
                                isScrubbing
                                    ? (absDegrees < 2.0 ? "1:1 EQUILIBRIUM" : (isWorkDominant ? "WORK DOMINANT (+)" : "RELAX DOMINANT (−)"))
                                    : (absDegrees < 2.0 ? "1:1 EQUILIBRIUM" : (isWorkDominant ? "WORK TARGET" : "RELAX LEAD"))
                            )
                            .font(BrandTheme.displayFont(size: 10, weight: .bold))
                            .tracking(1.0)
                            .foregroundStyle(activeColor)
                        }
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            let dx = value.location.x - dialCenter.x
                            let dy = value.location.y - dialCenter.y
                            let currentTouchRad = atan2(dy, dx)

                            if !isScrubbing {
                                isScrubbing = true
                                HapticManager.mediumImpact()
                                lastTouchAngle = currentTouchRad
                                scrubAngleDegrees = naturalReportDegrees
                                lastHapticDetent = Int(scrubAngleDegrees / 12.0)
                                return
                            }

                            guard let last = lastTouchAngle else {
                                lastTouchAngle = currentTouchRad
                                return
                            }

                            var delta = currentTouchRad - last
                            // Handle wrap-around seamlessly
                            if delta > .pi {
                                delta -= 2.0 * .pi
                            } else if delta < -.pi {
                                delta += 2.0 * .pi
                            }

                            let deltaDegrees = delta * 180.0 / .pi
                            // Clamping between -300° (anti-clockwise decimal ratio 0.0)
                            // and +330° (clockwise work ratio 5.1+)
                            let newAngle = max(-300.0, min(330.0, scrubAngleDegrees + deltaDegrees))
                            scrubAngleDegrees = newAngle
                            lastTouchAngle = currentTouchRad

                            let detent = Int(newAngle / 12.0)
                            if detent != lastHapticDetent {
                                lastHapticDetent = detent
                                HapticManager.rigidTick()
                            }
                        }
                        .onEnded { _ in
                            HapticManager.lightTick()
                            lastTouchAngle = nil
                            withAnimation(.spring(response: 0.45, dampingFraction: 0.75)) {
                                scrubAngleDegrees = naturalReportDegrees
                                isScrubbing = false
                            }
                        }
                )
            }
            .frame(width: 220, height: 220)
            .scaleEffect(isScrubbing ? 1.03 : 1.0)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: isScrubbing)

            // MARK: - Minimalist Twin Metric Boxes (Work & Relax)
            HStack(spacing: BrandTheme.spacingMD) {
                // Work Cell
                VStack(alignment: .leading, spacing: 4) {
                    Text("WORK")
                        .font(BrandTheme.displayFont(size: 11, weight: .bold))
                        .tracking(1.0)
                        .foregroundStyle(BrandTheme.textSecondary)

                    Text(DurationFormatting.shortHoursMinutes(minutes: simulatedWorkMinutes))
                        .font(BrandTheme.roundedMetricFont(size: 24, weight: .bold))
                        .foregroundStyle(BrandTheme.workGreen)
                        .contentTransition(.numericText())
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .telemetryCard(padding: 16, cornerRadius: 18)

                // Relax Cell
                VStack(alignment: .leading, spacing: 4) {
                    Text("RELAX")
                        .font(BrandTheme.displayFont(size: 11, weight: .bold))
                        .tracking(1.0)
                        .foregroundStyle(BrandTheme.textSecondary)

                    Text(DurationFormatting.shortHoursMinutes(minutes: simulatedRelaxMinutes))
                        .font(BrandTheme.roundedMetricFont(size: 24, weight: .bold))
                        .foregroundStyle(isWorkDominant ? BrandTheme.textPrimary : BrandTheme.alertRed)
                        .contentTransition(.numericText())
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .telemetryCard(padding: 16, cornerRadius: 18)
            }
        }
    }
}
