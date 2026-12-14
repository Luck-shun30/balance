import SwiftUI

public struct GoalProgressCard: View {
    public let evaluations: [GoalEvaluationResult]
    public var onManageGoals: () -> Void

    public init(
        evaluations: [GoalEvaluationResult],
        onManageGoals: @escaping () -> Void
    ) {
        self.evaluations = evaluations
        self.onManageGoals = onManageGoals
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: BrandTheme.spacingMD) {
            HStack {
                Label {
                    Text("Daily Goals")
                        .font(BrandTheme.displayFont(size: 17, weight: .bold))
                        .foregroundStyle(BrandTheme.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                } icon: {
                    Image(systemName: "target")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(BrandTheme.workGreen)
                }

                Spacer()

                Button {
                    onManageGoals()
                } label: {
                    HStack(spacing: 4) {
                        Text(evaluations.isEmpty ? "Set Goal" : "Manage")
                            .font(BrandTheme.captionFont(size: 11, weight: .bold))
                        Image(systemName: "chevron.right")
                            .font(.system(size: 9, weight: .bold))
                    }
                    .foregroundStyle(BrandTheme.textPrimary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(BrandTheme.surfaceGraphite))
                    .overlay(Capsule().strokeBorder(BrandTheme.cardBorder, lineWidth: 0.5))
                }
                .buttonStyle(PressStyle(scaleAmount: 0.94))
            }

            if evaluations.isEmpty {
                HStack(alignment: .center, spacing: 12) {
                    Image(systemName: "flag.checkered")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(BrandTheme.textSecondary)
                    Text("No active targets")
                        .font(BrandTheme.displayFont(size: 13, weight: .bold))
                        .foregroundStyle(BrandTheme.textPrimary)
                    Spacer()
                }
                .telemetryCard(padding: 12, cornerRadius: 14)
                .onTapGesture {
                    HapticManager.selection()
                    onManageGoals()
                }
            } else {
                VStack(spacing: BrandTheme.spacingMD) {
                    ForEach(evaluations) { eval in
                        TelemetryGoalCardView(evaluation: eval, onSelect: onManageGoals)
                    }
                }
            }
        }
    }
}

// MARK: - Modern Avionics Telemetry Goal Card

public struct TelemetryGoalCardView: View {
    @Environment(\.colorScheme) private var colorScheme
    public let evaluation: GoalEvaluationResult
    public var onSelect: () -> Void

    public init(evaluation: GoalEvaluationResult, onSelect: @escaping () -> Void) {
        self.evaluation = evaluation
        self.onSelect = onSelect
    }

    private var statusColor: Color {
        switch evaluation.status {
        case .met, .inProgress: return BrandTheme.workGreen
        case .exceededLimit: return BrandTheme.alertRed
        case .outsideRange, .awaitingActivity: return BrandTheme.relaxNeutral
        }
    }

    public var body: some View {
        Button(action: onSelect) {
            VStack(alignment: .leading, spacing: 10) {
                // Header Row
                HStack(alignment: .center, spacing: 8) {
                    Image(systemName: evaluation.goal.type.symbolName)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(statusColor)

                    Text(evaluation.headline)
                        .font(BrandTheme.displayFont(size: 15, weight: .bold))
                        .foregroundStyle(BrandTheme.textPrimary)

                    Spacer()

                    // Telemetry Status Badge
                    HStack(spacing: 4) {
                        Image(systemName: evaluation.status.symbolName)
                            .font(.system(size: 9, weight: .bold))
                        Text(evaluation.status.badgeLabel)
                            .font(BrandTheme.telemetryFont(size: 10, weight: .bold))
                    }
                    .foregroundStyle(statusColor)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(statusColor.opacity(colorScheme == .dark ? 0.12 : 0.08)))
                    .overlay(Capsule().strokeBorder(statusColor.opacity(0.3), lineWidth: 0.5))
                }

                // Precision Progress Track
                GeometryReader { geo in
                    let width = max(1, geo.size.width)
                    let fraction = CGFloat(max(0.0, min(1.0, evaluation.progressFraction)))
                    let fillWidth = max(4, width * fraction)

                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(BrandTheme.raisedSurface)
                            .frame(width: width, height: 6)

                        Capsule()
                            .fill(statusColor)
                            .frame(width: fillWidth, height: 6)
                            .shadow(color: statusColor.opacity(colorScheme == .dark ? 0.4 : 0.2), radius: 3)
                    }
                }
                .frame(height: 6)

                // Bottom Meta Row
                HStack {
                    Text(evaluation.detailCopy)
                        .font(BrandTheme.captionFont(size: 11, weight: .regular))
                        .foregroundStyle(BrandTheme.textSecondary)

                    Spacer()

                    let percentage = Int((evaluation.progressFraction * 100.0).rounded())
                    Text("\(percentage)%")
                        .font(BrandTheme.telemetryFont(size: 11, weight: .bold))
                        .foregroundStyle(statusColor)
                }
            }
            .telemetryCard(padding: 14, cornerRadius: 14)
        }
        .buttonStyle(PressStyle(scaleAmount: 0.98))
    }
}

// Backward-compatible alias for any views referencing TiltingGoalCardView
public typealias TiltingGoalCardView = TelemetryGoalCardView
