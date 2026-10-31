import SwiftUI

public struct TwoColorBalanceBar: View {
    public let workMinutes: Int
    public let relaxMinutes: Int
    public var showPercentageLabels: Bool

    public init(workMinutes: Int, relaxMinutes: Int, showPercentageLabels: Bool = true) {
        self.workMinutes = max(0, workMinutes)
        self.relaxMinutes = max(0, relaxMinutes)
        self.showPercentageLabels = showPercentageLabels
    }

    private var total: Int { workMinutes + relaxMinutes }

    private var workFraction: CGFloat {
        guard total > 0 else { return 0.5 }
        return CGFloat(workMinutes) / CGFloat(total)
    }

    private var workPercentageText: String {
        guard total > 0 else { return "0%" }
        return "\(Int((Double(workMinutes) / Double(total) * 100.0).rounded()))%"
    }

    private var relaxPercentageText: String {
        guard total > 0 else { return "0%" }
        return "\(Int((Double(relaxMinutes) / Double(total) * 100.0).rounded()))%"
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            GeometryReader { geo in
                let fullWidth = max(1, geo.size.width)
                let spacing: CGFloat = (workMinutes > 0 && relaxMinutes > 0) ? 4 : 0
                let available = max(0, fullWidth - spacing)
                let wWidth = total > 0 ? available * workFraction : fullWidth

                HStack(spacing: spacing) {
                    if total == 0 {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(BrandTheme.divider)
                            .frame(width: fullWidth, height: 12)
                    } else {
                        if workMinutes > 0 {
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(BrandTheme.workGreen)
                                .frame(width: max(8, wWidth), height: 12)
                        }
                        if relaxMinutes > 0 {
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(BrandTheme.relaxNeutral)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .strokeBorder(BrandTheme.textPrimary.opacity(0.35), lineWidth: 1)
                                )
                                .frame(maxWidth: .infinity, minHeight: 12, maxHeight: 12)
                        }
                    }
                }
            }
            .frame(height: 10)

            if showPercentageLabels {
                HStack {
                    HStack(spacing: 4) {
                        Image(systemName: "briefcase.fill")
                            .font(.caption2)
                            .foregroundStyle(BrandTheme.workGreen)
                        Text("Work \(workPercentageText)")
                            .font(.caption2.weight(.medium).monospacedDigit())
                            .foregroundStyle(BrandTheme.textSecondary)
                    }
                    Spacer()
                    HStack(spacing: 4) {
                        Text("Relax \(relaxPercentageText)")
                            .font(.caption2.weight(.medium).monospacedDigit())
                            .foregroundStyle(BrandTheme.textSecondary)
                        Image(systemName: "cup.and.saucer.fill")
                            .font(.caption2)
                            .foregroundStyle(BrandTheme.relaxNeutral)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Balance split: Work \(workPercentageText), Relax \(relaxPercentageText)")
    }
}
