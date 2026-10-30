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
                        .font(BrandTheme.displayFont(size: 18, weight: .bold))
                        .foregroundStyle(BrandTheme.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                } icon: {
                    Image(systemName: "target")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(BrandTheme.workGreen)
                }

                Spacer()

                Button {
                    onManageGoals()
                } label: {
                    HStack(spacing: 4) {
                        Text(evaluations.isEmpty ? "Set Goal" : "Manage")
                            .font(BrandTheme.captionFont(size: 12, weight: .bold))
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                    }
                    .foregroundStyle(BrandTheme.inkBlack)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(Color.white))
                    .overlay(Capsule().strokeBorder(Color.black, lineWidth: 1.5))
                }
                .buttonStyle(.plain)
            }

            if evaluations.isEmpty {
                HStack(alignment: .center, spacing: 12) {
                    Image(systemName: "flag.checkered")
                        .font(.title3)
                        .foregroundStyle(BrandTheme.textSecondary)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("No active goal configured")
                            .font(BrandTheme.displayFont(size: 14, weight: .bold))
                            .foregroundStyle(BrandTheme.textPrimary)
                        Text("Touch to set personal targets for work minutes or relax ceiling.")
                            .font(BrandTheme.captionFont(size: 12, weight: .regular))
                            .foregroundStyle(BrandTheme.textSecondary)
                    }
                    Spacer()
                }
                .neoBrutalCard(offsetColor: BrandTheme.shadowPeach, padding: 14, cornerRadius: 18)
                .onTapGesture {
                    onManageGoals()
                }
            } else {
                VStack(spacing: BrandTheme.spacingMD) {
                    ForEach(evaluations) { eval in
                        TiltingGoalCardView(evaluation: eval, onSelect: onManageGoals)
                    }
                }
            }
        }
    }
}

// MARK: - 3D Interactive Tilting Goal Card (Physics tilt on drag/touch)

public struct TiltingGoalCardView: View {
    public let evaluation: GoalEvaluationResult
    public var onSelect: () -> Void

    @State private var dragOffset: CGSize = .zero
    @State private var isDragging: Bool = false

    public init(evaluation: GoalEvaluationResult, onSelect: @escaping () -> Void) {
        self.evaluation = evaluation
        self.onSelect = onSelect
    }

    public var body: some View {
        let xRatio = max(-1.0, min(1.0, dragOffset.width / 130.0))
        let yRatio = max(-1.0, min(1.0, dragOffset.height / 70.0))
        let pitch = -Double(yRatio) * 14.0
        let roll = Double(xRatio) * 14.0

        let shadowOffsetX = 3.5 - CGFloat(xRatio) * 2.5
        let shadowOffsetY = 3.5 - CGFloat(yRatio) * 2.5

        let statusColor: Color = {
            switch evaluation.status {
            case .met, .inProgress: return BrandTheme.workGreen
            case .exceededLimit: return BrandTheme.alertRed
            case .outsideRange, .awaitingActivity: return BrandTheme.relaxNeutral
            }
        }()

        let backingColor: Color = {
            switch evaluation.goal.type {
            case .dailyWorkTarget: return BrandTheme.shadowMint
            case .dailyRelaxCeiling: return BrandTheme.shadowPeach
            case .workToRelaxRatioRange: return BrandTheme.shadowPurple
            }
        }()

        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 8) {
                Image(systemName: evaluation.goal.type.symbolName)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(statusColor)

                Text(evaluation.headline)
                    .font(BrandTheme.displayFont(size: 15, weight: .bold))
                    .foregroundStyle(BrandTheme.textPrimary)

                Spacer()

                HStack(spacing: 4) {
                    Image(systemName: evaluation.status.symbolName)
                        .font(.system(size: 10, weight: .bold))
                    Text(evaluation.status.badgeLabel)
                        .font(BrandTheme.captionFont(size: 11, weight: .bold))
                }
                .foregroundStyle(statusColor)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Capsule().fill(Color.white))
                .overlay(Capsule().strokeBorder(Color.black, lineWidth: 1.2))

                Image(systemName: "hand.tap.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(BrandTheme.textSecondary.opacity(0.6))
            }

            // Progress bar
            GeometryReader { geo in
                let width = max(1, geo.size.width)
                let fillWidth = max(6, width * CGFloat(max(0.0, min(1.0, evaluation.progressFraction))))
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(BrandTheme.raisedSurface)
                        .overlay(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .strokeBorder(Color.black, lineWidth: 1.2)
                        )
                        .frame(width: width, height: 9)

                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(statusColor)
                        .overlay(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .strokeBorder(Color.black, lineWidth: 1.2)
                        )
                        .frame(width: evaluation.progressFraction > 0 ? fillWidth : 0, height: 9)
                }
            }
            .frame(height: 9)

            HStack {
                Text(evaluation.detailCopy)
                    .font(BrandTheme.captionFont(size: 12, weight: .regular))
                    .foregroundStyle(evaluation.status.isAlertState ? BrandTheme.alertRed : BrandTheme.textSecondary)

                Spacer(minLength: 4)

                if let met = evaluation.daysMetCount, let total = evaluation.totalEvaluatedDays {
                    Text("\(met)/\(total) days met")
                        .font(BrandTheme.captionFont(size: 11, weight: .bold).monospacedDigit())
                        .foregroundStyle(BrandTheme.textPrimary)
                }
            }
        }
        .padding(14)
        .background(
            ZStack {
                // Reactive solid offset shadow backing
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(backingColor)
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(Color.black, lineWidth: 1.8)
                    )
                    .offset(x: shadowOffsetX, y: shadowOffsetY)

                // Foreground Card
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color.white)
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(Color.black, lineWidth: 1.8)
                    )
            }
        )
        .rotation3DEffect(
            .degrees(pitch),
            axis: (x: 1.0, y: 0.0, z: 0.0),
            perspective: 0.4
        )
        .rotation3DEffect(
            .degrees(roll),
            axis: (x: 0.0, y: 1.0, z: 0.0),
            perspective: 0.4
        )
        .scaleEffect(isDragging ? 1.02 : 1.0)
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    withAnimation(.interactiveSpring(response: 0.2, dampingFraction: 0.6)) {
                        dragOffset = value.translation
                        isDragging = true
                    }
                }
                .onEnded { value in
                    let distance = hypot(value.translation.width, value.translation.height)
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) {
                        dragOffset = .zero
                        isDragging = false
                    }
                    if distance < 12 {
                        onSelect()
                    }
                }
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(evaluation.headline), \(evaluation.detailCopy). Double tap to edit.")
    }
}
