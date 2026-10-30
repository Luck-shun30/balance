import SwiftUI

public struct ManualAdjustmentsSheet: View {
    @EnvironmentObject private var store: AppDataStore
    @Environment(\.dismiss) private var dismiss

    @State private var selectedDate: Date = Date()
    @State private var selectedClass: AdjustableClass = .work
    @State private var isAddition: Bool = true
    @State private var hours: Int = 0
    @State private var minutes: Int = 20
    @State private var reasonNote: String = ""
    @State private var editingAdjustmentID: UUID? = nil
    @State private var adjustmentPendingDelete: ManualAdjustment? = nil
    @State private var validationMessage: String? = nil

    public init() {}

    private var selectedLocalDay: LocalCalendarDay {
        LocalCalendarDay(date: selectedDate, calendar: store.activeCalendar)
    }

    private var daySummary: DayBreakdownSummary {
        let dedup = UsageAggregationEngine.deduplicateBuckets(store.activeBuckets)
        return UsageAggregationEngine.summarizeDay(
            localDay: selectedLocalDay,
            deduplicatedBuckets: dedup,
            classifications: store.classificationMap,
            adjustments: store.activeAdjustments,
            calendar: store.activeCalendar
        )
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                BrandTheme.canvasMidnight.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: BrandTheme.spacingLG) {
                        // Transparency Notice
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: "doc.badge.plus")
                                .foregroundStyle(BrandTheme.workGreen)
                                .padding(.top, 2)
                            Text("Manual adjustments correct imperfect source data (such as offline study or a background video). Source records are never overwritten and remain separately visible.")
                                .font(.caption)
                                .foregroundStyle(BrandTheme.textSecondary)
                        }
                        .graphiteCard(padding: 14)

                        // Undo Banner when available
                        if let undoDesc = store.lastAdjustmentUndoDescription {
                            HStack(spacing: 10) {
                                Image(systemName: "arrow.uturn.backward.circle.fill")
                                    .foregroundStyle(BrandTheme.workGreen)
                                Text(undoDesc)
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(BrandTheme.textPrimary)
                                Spacer()
                                Button("Undo") {
                                    store.undoLastAdjustmentChange()
                                }
                                .font(.caption.weight(.bold))
                                .foregroundStyle(BrandTheme.workGreen)
                            }
                            .padding(12)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(BrandTheme.raisedSurface)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .strokeBorder(BrandTheme.workGreen.opacity(0.6), lineWidth: 1)
                            )
                        }

                        // Selected Date Source vs. Adjusted Summary Card
                        selectedDayBreakdownCard

                        // Add / Edit Adjustment Form
                        adjustmentFormCard

                        // Existing Adjustments List
                        existingAdjustmentsList
                    }
                    .padding(.horizontal, BrandTheme.screenGutter)
                    .padding(.vertical, BrandTheme.spacingMD)
                }
            }
            .navigationTitle("Manual Adjustments")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(BrandTheme.textPrimary)
                }
            }
            .alert(
                "Delete Manual Adjustment?",
                isPresented: Binding(
                    get: { adjustmentPendingDelete != nil },
                    set: { if !$0 { adjustmentPendingDelete = nil } }
                ),
                presenting: adjustmentPendingDelete
            ) { item in
                Button("Delete Adjustment", role: .destructive) {
                    store.deleteAdjustment(id: item.id)
                    adjustmentPendingDelete = nil
                }
                Button("Cancel", role: .cancel) {
                    adjustmentPendingDelete = nil
                }
            } message: { item in
                Text("Delete \(item.classification.displayName) adjustment (\(DurationFormatting.signedHoursMinutes(minutes: item.signedMinutes))) on \(item.localDate.isoDateString)? Source data will remain intact.")
            }
        }
    }

    private var selectedDayBreakdownCard: some View {
        let summary = daySummary

        return VStack(alignment: .leading, spacing: BrandTheme.spacingMD) {
            HStack {
                Text("Source vs. Adjusted (\(selectedLocalDay.isoDateString))")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(BrandTheme.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text("Ratio \(summary.ratioDisplay)")
                    .font(.caption.weight(.bold).monospacedDigit())
                    .foregroundStyle(BrandTheme.workGreen)
            }

            HStack(spacing: BrandTheme.spacingMD) {
                VStack(alignment: .leading, spacing: 4) {
                    Label("Work", systemImage: "briefcase.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(BrandTheme.workGreen)
                    Text("Source: \(DurationFormatting.shortHoursMinutes(minutes: summary.rawSourceWorkMinutes))")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(BrandTheme.textSecondary)
                    Text("Adjustments: \(DurationFormatting.signedHoursMinutes(minutes: summary.manualWorkAdjustmentMinutes))")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(BrandTheme.textSecondary)
                    Text("Adjusted: \(DurationFormatting.shortHoursMinutes(minutes: summary.adjustedWorkMinutes))")
                        .font(.subheadline.weight(.bold).monospacedDigit())
                        .foregroundStyle(BrandTheme.textPrimary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(BrandTheme.raisedSurface)
                )

                VStack(alignment: .leading, spacing: 4) {
                    Label("Relax", systemImage: "cup.and.saucer.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(BrandTheme.relaxNeutral)
                    Text("Source: \(DurationFormatting.shortHoursMinutes(minutes: summary.rawSourceRelaxMinutes))")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(BrandTheme.textSecondary)
                    Text("Adjustments: \(DurationFormatting.signedHoursMinutes(minutes: summary.manualRelaxAdjustmentMinutes))")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(BrandTheme.textSecondary)
                    Text("Adjusted: \(DurationFormatting.shortHoursMinutes(minutes: summary.adjustedRelaxMinutes))")
                        .font(.subheadline.weight(.bold).monospacedDigit())
                        .foregroundStyle(BrandTheme.textPrimary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(BrandTheme.raisedSurface)
                )
            }

            if summary.wasWorkClampedAtZero || summary.wasRelaxClampedAtZero {
                Text("Note: Negative adjustments exceed source minutes on this day. Displayed total is clamped at 0m while preserving your signed adjustment record.")
                    .font(.caption2)
                    .foregroundStyle(BrandTheme.relaxNeutral)
            }
        }
        .graphiteCard()
    }

    private var adjustmentFormCard: some View {
        VStack(alignment: .leading, spacing: BrandTheme.spacingMD) {
            HStack {
                Text(editingAdjustmentID == nil ? "Add Manual Adjustment" : "Edit Manual Adjustment")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(BrandTheme.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                if editingAdjustmentID != nil {
                    Button("Cancel Edit") {
                        resetForm()
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(BrandTheme.textSecondary)
                }
            }

            DatePicker(
                "Date",
                selection: $selectedDate,
                displayedComponents: [.date]
            )
            .font(.subheadline)
            .foregroundStyle(BrandTheme.textPrimary)
            .colorScheme(.dark)

            VStack(alignment: .leading, spacing: 6) {
                Text("Category Class")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(BrandTheme.textSecondary)
                Picker("Class", selection: $selectedClass) {
                    ForEach(AdjustableClass.allCases) { cls in
                        Text(cls.displayName).tag(cls)
                    }
                }
                .pickerStyle(.segmented)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Direction")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(BrandTheme.textSecondary)
                Picker("Direction", selection: $isAddition) {
                    Text("Add Time (+)").tag(true)
                    Text("Subtract Time (−)").tag(false)
                }
                .pickerStyle(.segmented)
            }

            VStack(alignment: .leading, spacing: 8) {
                Stepper("Hours: \(hours)h", value: $hours, in: 0...10)
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(BrandTheme.textPrimary)
                Stepper("Minutes: \(minutes)m", value: $minutes, in: 0...55, step: 5)
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(BrandTheme.textPrimary)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Reason Note")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(BrandTheme.textSecondary)
                TextField("e.g. Offline reading, whiteboard session, background audio…", text: $reasonNote)
                    .padding(12)
                    .foregroundStyle(BrandTheme.textPrimary)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(BrandTheme.raisedSurface)
                    )
            }

            if let validationMessage {
                Text(validationMessage)
                    .font(.caption)
                    .foregroundStyle(BrandTheme.alertRed)
            }

            Button {
                saveAdjustment()
            } label: {
                Text(editingAdjustmentID == nil ? "Save Adjustment" : "Update Adjustment")
                    .font(.subheadline.weight(.bold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .foregroundStyle(BrandTheme.midnightFixed)
                    .background(
                        RoundedRectangle(cornerRadius: BrandTheme.controlCornerRadius, style: .continuous)
                            .fill(BrandTheme.workGreen)
                    )
            }
            .buttonStyle(.plain)
        }
        .graphiteCard()
    }

    private var existingAdjustmentsList: some View {
        VStack(alignment: .leading, spacing: BrandTheme.spacingSM) {
            Text("Recorded Adjustments (\(store.activeAdjustments.count))")
                .font(.headline.weight(.semibold))
                .foregroundStyle(BrandTheme.textPrimary)
                .accessibilityAddTraits(.isHeader)

            if store.activeAdjustments.isEmpty {
                Text("No manual adjustments recorded in this data mode yet.")
                    .font(.caption)
                    .foregroundStyle(BrandTheme.textSecondary)
                    .padding(.vertical, 8)
            } else {
                ForEach(store.activeAdjustments) { item in
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: item.classification.symbolName)
                            .font(.subheadline)
                            .foregroundStyle(item.classification == .work ? BrandTheme.workGreen : BrandTheme.relaxNeutral)
                            .frame(width: 32, height: 32)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(BrandTheme.raisedSurface)
                            )

                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text("\(item.classification.displayName) \(DurationFormatting.signedHoursMinutes(minutes: item.signedMinutes))")
                                    .font(.subheadline.weight(.bold).monospacedDigit())
                                    .foregroundStyle(BrandTheme.textPrimary)
                                Spacer()
                                Text(item.localDate.isoDateString)
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(BrandTheme.textSecondary)
                            }

                            Text(item.reason)
                                .font(.caption)
                                .foregroundStyle(BrandTheme.textSecondary)

                            HStack(spacing: 16) {
                                Button {
                                    loadForEditing(item)
                                } label: {
                                    Label("Edit", systemImage: "pencil")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(BrandTheme.workGreen)
                                }
                                .buttonStyle(.plain)

                                Button(role: .destructive) {
                                    adjustmentPendingDelete = item
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(BrandTheme.alertRed)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.top, 2)
                        }
                    }
                    .graphiteCard(padding: 12, cornerRadius: 16)
                }
            }
        }
    }

    private func saveAdjustment() {
        let totalMinutes = hours * 60 + minutes
        guard totalMinutes > 0 else {
            validationMessage = "Enter a duration of at least 5 minutes."
            return
        }
        let cleanedReason = reasonNote.trimmingCharacters(in: .whitespacesAndNewlines)
        let effectiveReason = cleanedReason.isEmpty ? "Manual adjustment" : cleanedReason
        let signedSeconds = (isAddition ? 1 : -1) * totalMinutes * 60

        let record = ManualAdjustment(
            id: editingAdjustmentID ?? UUID(),
            localDate: selectedLocalDay,
            classification: selectedClass,
            signedDurationSeconds: signedSeconds,
            reason: effectiveReason
        )
        store.addOrUpdateAdjustment(record)
        resetForm()
    }

    private func loadForEditing(_ item: ManualAdjustment) {
        editingAdjustmentID = item.id
        selectedDate = item.localDate.startDate(in: store.activeCalendar)
        selectedClass = item.classification
        isAddition = item.signedDurationSeconds >= 0
        let absMins = abs(item.signedMinutes)
        hours = absMins / 60
        minutes = (absMins % 60 / 5) * 5
        reasonNote = item.reason
        validationMessage = nil
    }

    private func resetForm() {
        editingAdjustmentID = nil
        hours = 0
        minutes = 20
        reasonNote = ""
        validationMessage = nil
    }
}
