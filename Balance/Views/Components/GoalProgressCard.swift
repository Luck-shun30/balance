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
                    Text("Goal Progress")
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(BrandTheme.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                } icon: {
                    Image(systemName: "target")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(BrandTheme.workGreen)
                }

                Spacer()

                Button {
                    onManageGoals()
                } label: {
                    HStack(spacing: 4) {
                        Text(evaluations.isEmpty ? "Set Goal" : "Manage")
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.bold))
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(BrandTheme.workGreen)
                }
                .buttonStyle(.plain)
            }

            if evaluations.isEmpty {
                HStack(alignment: .center, spacing: 12) {
                    Image(systemName: "flag.Checkered")
                        .font(.title3)
                        .foregroundStyle(BrandTheme.textSecondary)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("No active goal configured")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(BrandTheme.textPrimary)
                        Text("Goals are personal targets for work minutes, a relax ceiling, or a ratio range. They never block apps.")
                            .font(.caption)
                            .foregroundStyle(BrandTheme.textSecondary)
                    }
                    Spacer()
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: BrandTheme.controlCornerRadius, style: .continuous)
                        .fill(BrandTheme.raisedSurface)
                )
            } else {
                VStack(spacing: BrandTheme.spacingSM) {
                    ForEach(evaluations) { eval in
                        singleGoalRow(eval)
                    }
                }
            }
        }
        .graphiteCard()
    }

    private func singleGoalRow(_ eval: GoalEvaluationResult) -> some View {
        let statusColor: Color = {
            switch eval.status {
            case .met: return BrandTheme.workGreen
            case .inProgress: return BrandTheme.workGreen
            case .exceededLimit: return BrandTheme.alertRed
            case .outsideRange, .awaitingActivity: return BrandTheme.relaxNeutral
            }
        }()

        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 8) {
                Image(systemName: eval.goal.type.symbolName)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(statusColor)

                Text(eval.headline)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(BrandTheme.textPrimary)

                Spacer()

                // Non-color status badge pairing icon + label + color
                HStack(spacing: 4) {
                    Image(systemName: eval.status.symbolName)
                        .font(.caption2.weight(.bold))
                    Text(eval.status.badgeLabel)
                        .font(.caption2.weight(.bold))
                        .tracking(0.3)
                }
                .foregroundStyle(statusColor)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Capsule().fill(BrandTheme.surfaceGraphite))
                .overlay(Capsule().strokeBorder(statusColor.opacity(0.6), lineWidth: 1))
            }

            // Progress bar
            GeometryReader { geo in
                let width = max(1, geo.size.width)
                let fillWidth = max(6, width * CGFloat(max(0.0, min(1.0, eval.progressFraction))))
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(BrandTheme.divider)
                        .frame(width: width, height: 8)

                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(statusColor)
                        .frame(width: eval.progressFraction > 0 ? fillWidth : 0, height: 8)
                }
            }
            .frame(height: 8)

            HStack {
                Text(eval.detailCopy)
                    .font(.caption)
                    .foregroundStyle(eval.status.isAlertState ? BrandTheme.alertRed : BrandTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 4)

                if let met = eval.daysMetCount, let total = eval.totalEvaluatedDays {
                    Text("\(met)/\(total) days met")
                        .font(.caption2.weight(.semibold).monospacedDigit())
                        .foregroundStyle(BrandTheme.textPrimary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(BrandTheme.surfaceGraphite))
                }
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: BrandTheme.controlCornerRadius, style: .continuous)
                .fill(BrandTheme.raisedSurface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: BrandTheme.controlCornerRadius, style: .continuous)
                .strokeBorder(eval.status.isAlertState ? BrandTheme.alertRed.opacity(0.7) : BrandTheme.divider, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
    }
}
