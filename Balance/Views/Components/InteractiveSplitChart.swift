import SwiftUI
import Charts

public struct InteractiveSplitChart: View {
    public let title: String
    public let subtitle: String
    public let points: [ChartSeriesPoint]
    @Binding public var style: ChartPresentationStyle

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selectedPointID: String?
    @State private var showAccessibleTable: Bool = false

    public init(
        title: String,
        subtitle: String,
        points: [ChartSeriesPoint],
        style: Binding<ChartPresentationStyle>
    ) {
        self.title = title
        self.subtitle = subtitle
        self.points = points
        self._style = style
    }

    private var selectedPoint: ChartSeriesPoint? {
        guard let selectedPointID else { return nil }
        return points.first(where: { $0.id == selectedPointID })
    }

    private var activePoints: [ChartSeriesPoint] {
        // For Today (24 hourly points), show hours 6..23 when earlier hours are 0 so bars are spacious and easy to tap
        if points.count == 24 {
            let earlyHasData = points.prefix(6).contains { $0.workMinutes > 0 || $0.relaxMinutes > 0 || $0.unclassifiedMinutes > 0 }
            if !earlyHasData {
                return Array(points.dropFirst(6))
            }
        }
        return points
    }

    private var maxPointMinutes: Int {
        let maxVal = activePoints.map { point in
            switch style {
            case .stackedBars:
                return point.workMinutes + point.relaxMinutes
            case .pairedBars, .trendLine:
                return max(point.workMinutes, point.relaxMinutes)
            }
        }.max() ?? 60
        return max(30, maxVal)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: BrandTheme.spacingMD) {
            // Header & Accessible Table Toggle
            HStack(alignment: .top, spacing: BrandTheme.spacingSM) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(BrandTheme.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(BrandTheme.textSecondary)
                }

                Spacer(minLength: 4)

                HStack(spacing: 6) {
                    Menu {
                        ForEach(ChartPresentationStyle.allCases) { item in
                            Button {
                                if reduceMotion {
                                    style = item
                                } else {
                                    withAnimation(.easeInOut(duration: 0.18)) {
                                        style = item
                                    }
                                }
                            } label: {
                                Label(item.displayName, systemImage: style == item ? "checkmark" : chartStyleIcon(item))
                            }
                        }
                    } label: {
                        Image(systemName: chartStyleIcon(style))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(BrandTheme.textPrimary)
                            .frame(width: 32, height: 32)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(BrandTheme.raisedSurface)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(BrandTheme.divider, lineWidth: 1)
                            )
                    }
                    .accessibilityLabel("Chart style: \(style.displayName)")

                    Button {
                        if reduceMotion {
                            showAccessibleTable.toggle()
                        } else {
                            withAnimation(.easeInOut(duration: 0.18)) {
                                showAccessibleTable.toggle()
                            }
                        }
                    } label: {
                        Label(showAccessibleTable ? "Chart" : "Table", systemImage: showAccessibleTable ? "chart.bar" : "list.bullet.rectangle")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(BrandTheme.textPrimary)
                            .padding(.horizontal, 10)
                            .frame(height: 32)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(BrandTheme.raisedSurface)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(BrandTheme.divider, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(showAccessibleTable ? "Switch to visual chart" : "Switch to accessible data table")
                }
            }

            // Legend with non-color cues
            HStack(spacing: BrandTheme.spacingLG) {
                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(BrandTheme.workGreen)
                        .frame(width: 12, height: 12)
                    Image(systemName: "briefcase.fill")
                        .font(.caption2)
                        .foregroundStyle(BrandTheme.workGreen)
                    Text("Work (Solid)")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(BrandTheme.textSecondary)
                }

                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(BrandTheme.relaxNeutral)
                        .overlay(
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .strokeBorder(BrandTheme.textPrimary.opacity(0.5), lineWidth: 1)
                        )
                        .frame(width: 12, height: 12)
                    Image(systemName: "cup.and.saucer.fill")
                        .font(.caption2)
                        .foregroundStyle(BrandTheme.relaxNeutral)
                    Text("Relax (Outlined/Dashed)")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(BrandTheme.textSecondary)
                }

                Spacer()
            }

            // Transient Liquid Glass Inspection Overlay when a mark is selected
            if let selected = selectedPoint {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(selected.detailedDateLabel)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(BrandTheme.textPrimary)
                        HStack(spacing: 12) {
                            Label("Work: \(DurationFormatting.shortHoursMinutes(minutes: selected.workMinutes))", systemImage: "briefcase.fill")
                                .font(.caption2.monospacedDigit().weight(.semibold))
                                .foregroundStyle(BrandTheme.workGreen)
                            Label("Relax: \(DurationFormatting.shortHoursMinutes(minutes: selected.relaxMinutes))", systemImage: "cup.and.saucer.fill")
                                .font(.caption2.monospacedDigit().weight(.semibold))
                                .foregroundStyle(BrandTheme.relaxNeutral)
                            Text("Ratio \(selected.ratioFormatted)")
                                .font(.caption2.monospacedDigit().weight(.bold))
                                .foregroundStyle(BrandTheme.textPrimary)
                        }
                        if selected.unclassifiedMinutes > 0 {
                            Text("Unclassified: \(DurationFormatting.shortHoursMinutes(minutes: selected.unclassifiedMinutes))")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(BrandTheme.textSecondary)
                        }
                    }
                    Spacer(minLength: 4)
                    Button {
                        selectedPointID = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.subheadline)
                            .foregroundStyle(BrandTheme.textSecondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear selected chart point")
                }
                .padding(12)
                .selectiveGlass(in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }

            if showAccessibleTable {
                accessibleDataTable
            } else {
                visualChartCanvas
                interactiveMarkSelectorRow
            }
        }
        .graphiteCard()
    }

    @ViewBuilder
    private var visualChartCanvas: some View {
        Chart {
            ForEach(activePoints) { pt in
                switch style {
                case .stackedBars:
                    BarMark(
                        x: .value("Period", pt.id),
                        y: .value("Minutes", pt.workMinutes)
                    )
                    .foregroundStyle(BrandTheme.workGreen)
                    .opacity(selectedPointID == nil || selectedPointID == pt.id ? 1.0 : 0.45)

                    BarMark(
                        x: .value("Period", pt.id),
                        y: .value("Minutes", pt.relaxMinutes)
                    )
                    .foregroundStyle(BrandTheme.relaxNeutral)
                    .opacity(selectedPointID == nil || selectedPointID == pt.id ? 1.0 : 0.45)

                case .pairedBars:
                    BarMark(
                        x: .value("Period", pt.id),
                        y: .value("Minutes", pt.workMinutes)
                    )
                    .foregroundStyle(BrandTheme.workGreen)
                    .position(by: .value("Series", "Work"))
                    .opacity(selectedPointID == nil || selectedPointID == pt.id ? 1.0 : 0.45)

                    BarMark(
                        x: .value("Period", pt.id),
                        y: .value("Minutes", pt.relaxMinutes)
                    )
                    .foregroundStyle(BrandTheme.relaxNeutral)
                    .position(by: .value("Series", "Relax"))
                    .opacity(selectedPointID == nil || selectedPointID == pt.id ? 1.0 : 0.45)

                case .trendLine:
                    LineMark(
                        x: .value("Period", pt.id),
                        y: .value("Work", pt.workMinutes),
                        series: .value("Series", "Work")
                    )
                    .foregroundStyle(BrandTheme.workGreen)
                    .lineStyle(StrokeStyle(lineWidth: 2.5))
                    .symbol(.circle)

                    PointMark(
                        x: .value("Period", pt.id),
                        y: .value("Work", pt.workMinutes)
                    )
                    .foregroundStyle(BrandTheme.workGreen)

                    LineMark(
                        x: .value("Period", pt.id),
                        y: .value("Relax", pt.relaxMinutes),
                        series: .value("Series", "Relax")
                    )
                    .foregroundStyle(BrandTheme.relaxNeutral)
                    .lineStyle(StrokeStyle(lineWidth: 2.0, dash: [5, 3]))
                    .symbol(.square)

                    PointMark(
                        x: .value("Period", pt.id),
                        y: .value("Relax", pt.relaxMinutes)
                    )
                    .foregroundStyle(BrandTheme.relaxNeutral)
                }
            }
        }
        .chartXSelection(value: $selectedPointID)
        .chartYScale(domain: 0...Int(Double(maxPointMinutes) * 1.15))
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.75))
                    .foregroundStyle(BrandTheme.divider)
                AxisValueLabel {
                    if let mins = value.as(Int.self) {
                        Text(DurationFormatting.shortHoursMinutes(minutes: mins))
                            .font(BrandTheme.captionFont(size: 10).monospacedDigit())
                            .foregroundStyle(BrandTheme.textSecondary)
                    }
                }
            }
        }
        .chartXAxis {
            AxisMarks(values: xAxisStridePointIDs) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                    .foregroundStyle(BrandTheme.divider.opacity(0.5))
                AxisValueLabel {
                    if let id = value.as(String.self),
                       let pt = activePoints.first(where: { $0.id == id }) {
                        Text(pt.label)
                            .font(BrandTheme.captionFont(size: 10).monospacedDigit())
                            .foregroundStyle(BrandTheme.textSecondary)
                    }
                }
            }
        }
        .frame(height: 196)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibleChartSummary)
    }

    private var interactiveMarkSelectorRow: some View {
        HStack(spacing: 8) {
            Image(systemName: "hand.tap")
                .font(.caption2)
                .foregroundStyle(BrandTheme.textSecondary)
            Text("Drag or tap along the chart to inspect any point")
                .font(BrandTheme.captionFont(size: 11, weight: .regular))
                .foregroundStyle(BrandTheme.textSecondary)
            Spacer()
            if selectedPointID != nil {
                Button("Clear") {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        selectedPointID = nil
                    }
                }
                .font(BrandTheme.captionFont(size: 11, weight: .bold))
                .foregroundStyle(BrandTheme.workGreen)
            }
        }
        .padding(.top, 4)
    }

    private var accessibleDataTable: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Interval")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(BrandTheme.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("Work")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(BrandTheme.workGreen)
                    .frame(width: 66, alignment: .trailing)
                Text("Relax")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(BrandTheme.relaxNeutral)
                    .frame(width: 66, alignment: .trailing)
                Text("Ratio")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(BrandTheme.textPrimary)
                    .frame(width: 64, alignment: .trailing)
            }
            .padding(.vertical, 8)
            .overlay(alignment: .bottom) {
                Rectangle().fill(BrandTheme.divider).frame(height: 1)
            }

            ForEach(activePoints) { pt in
                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(pt.label)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(BrandTheme.textPrimary)
                        if pt.isPartialInterval {
                            Text("Partial")
                                .font(.system(size: 10))
                                .foregroundStyle(BrandTheme.textSecondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Text(DurationFormatting.shortHoursMinutes(minutes: pt.workMinutes))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(BrandTheme.workGreen)
                        .frame(width: 66, alignment: .trailing)

                    Text(DurationFormatting.shortHoursMinutes(minutes: pt.relaxMinutes))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(BrandTheme.relaxNeutral)
                        .frame(width: 66, alignment: .trailing)

                    Text(pt.ratioFormatted)
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(BrandTheme.textPrimary)
                        .frame(width: 64, alignment: .trailing)
                }
                .padding(.vertical, 7)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(BrandTheme.divider.opacity(0.5)).frame(height: 0.5)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private var xAxisStridePointIDs: [String] {
        let count = activePoints.count
        guard count > 0 else { return [] }
        if count <= 8 {
            return activePoints.map(\.id)
        }
        let step = max(2, count / 6)
        return activePoints.enumerated().compactMap { idx, pt in
            (idx % step == 0 || idx == count - 1) ? pt.id : nil
        }
    }

    private func chartStyleIcon(_ s: ChartPresentationStyle) -> String {
        switch s {
        case .stackedBars: return "chart.bar.fill"
        case .pairedBars: return "chart.bar.xaxis"
        case .trendLine: return "chart.xyaxis.line"
        }
    }

    private var accessibleChartSummary: String {
        let totalWork = activePoints.reduce(0) { $0 + $1.workMinutes }
        let totalRelax = activePoints.reduce(0) { $0 + $1.relaxMinutes }
        return "\(title). \(activePoints.count) intervals. Total work \(DurationFormatting.accessibleDuration(minutes: totalWork)), total relax \(DurationFormatting.accessibleDuration(minutes: totalRelax)). Use interval buttons or switch to Table view for individual values."
    }
}
