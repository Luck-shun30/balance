import SwiftUI

public struct ManualAdjustmentsSheet: View {
    @EnvironmentObject private var store: AppDataStore
    @Environment(\.dismiss) private var dismiss

    @State private var selectedDate: Date = Date()
    @State private var selectedClass: AdjustableClass = .work
    @State private var selectedCategory: String = "Deep Work"
    @State private var isAddition: Bool = true
    @State private var hours: Int = 0
    @State private var minutes: Int = 30
    @State private var reasonNote: String = "Deep Work"
    @State private var editingAdjustmentID: UUID? = nil
    @State private var adjustmentPendingDelete: ManualAdjustment? = nil
    @State private var validationMessage: String? = nil

    private let workCategories = ["Deep Work", "Meeting", "Offline Study", "Paper Notes", "Other Work"]
    private let relaxCategories = ["Break / Nap", "Exercise", "Meditation", "Reading", "Other Relax"]

    public init() {}

    private var selectedLocalDay: LocalCalendarDay {
        LocalCalendarDay(date: selectedDate, calendar: store.activeCalendar)
    }

    /// Five-minute steps, plus the exact minutes of the record being edited.
    private var minuteOptions: [Int] {
        let edited = store.activeAdjustments.first { $0.id == editingAdjustmentID }
        let saved = edited.map { abs($0.signedMinutes) % 60 } ?? 0
        return Set(stride(from: 0, through: 55, by: 5)).union([saved]).sorted()
    }

    private var totalDurationMinutes: Int {
        hours * 60 + minutes
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                BrandTheme.canvasMidnight.ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: BrandTheme.spacingLG) {
                        if let undoDesc = store.lastAdjustmentUndoDescription {
                            HStack(spacing: 10) {
                                Image(systemName: "arrow.uturn.backward.circle.fill")
                                    .foregroundStyle(BrandTheme.accentBlue)
                                Text(undoDesc)
                                    .font(BrandTheme.captionFont(size: 12, weight: .medium))
                                    .foregroundStyle(BrandTheme.textPrimary)
                                    .lineLimit(2)
                                Spacer(minLength: 6)
                                Button("Undo") {
                                    store.undoLastAdjustmentChange()
                                }
                                .font(BrandTheme.captionFont(size: 12, weight: .bold))
                                .foregroundStyle(BrandTheme.accentBlue)
                            }
                            .telemetryCard(padding: 12, cornerRadius: 16)
                        }

                        // MARK: - Alarm-Clock Inspired Duration Picker Card
                        timePickerAlarmCard

                        // MARK: - Classification & Direction Selectors
                        controlsCard

                        // MARK: - Log Action Button
                        actionButton

                        // MARK: - Existing Logged Records
                        if !store.activeAdjustments.isEmpty {
                            existingAdjustmentsList
                        }

                        Spacer(minLength: 40)
                    }
                    .padding(.horizontal, BrandTheme.screenGutter)
                    .padding(.top, BrandTheme.spacingMD)
                }
            }
            // Above this size the wheels and filters no longer fit a small iPhone.
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .navigationTitle(editingAdjustmentID == nil ? "Log Session" : "Edit Session")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if editingAdjustmentID != nil {
                        Button("Cancel") {
                            resetForm()
                        }
                        .font(BrandTheme.captionFont(size: 15, weight: .regular))
                        .foregroundStyle(BrandTheme.textSecondary)
                    }
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .font(BrandTheme.displayFont(size: 15, weight: .semibold))
                    .foregroundStyle(BrandTheme.accentBlue)
                }
            }
            .alert(
                "Delete Record?",
                isPresented: Binding(
                    get: { adjustmentPendingDelete != nil },
                    set: { if !$0 { adjustmentPendingDelete = nil } }
                ),
                presenting: adjustmentPendingDelete
            ) { item in
                Button("Delete", role: .destructive) {
                    HapticManager.success()
                    store.deleteAdjustment(id: item.id)
                    adjustmentPendingDelete = nil
                }
                Button("Cancel", role: .cancel) {
                    adjustmentPendingDelete = nil
                }
            } message: { item in
                Text("Remove \(item.classification.displayName) (\(DurationFormatting.signedHoursMinutes(minutes: item.signedMinutes)))?")
            }
        }
    }

    // MARK: - Alarm Clock Drum Wheel Duration Card
    private var timePickerAlarmCard: some View {
        VStack(spacing: 12) {
            // Digital Readout Banner
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(isAddition ? "+" : "−")
                    .font(BrandTheme.displayFont(size: 32, weight: .bold))
                    .foregroundStyle(isAddition ? (selectedClass == .work ? BrandTheme.workGreen : BrandTheme.alertRed) : BrandTheme.alertRed)

                Text(DurationFormatting.shortHoursMinutes(minutes: totalDurationMinutes))
                    .font(BrandTheme.roundedMetricFont(size: 46, weight: .heavy))
                    .foregroundStyle(BrandTheme.textPrimary)
                    .contentTransition(.numericText())
            }
            .padding(.top, 4)

            // Alarm-Clock Style Wheel Pickers
            HStack(spacing: 0) {
                // Hours Wheel
                VStack(spacing: 2) {
                    Picker("Hours", selection: $hours) {
                        ForEach(0...12, id: \.self) { h in
                            Text("\(h) h")
                                .font(BrandTheme.roundedMetricFont(size: 22, weight: .semibold))
                                .foregroundStyle(BrandTheme.textPrimary)
                                .tag(h)
                        }
                    }
                    .pickerStyle(.wheel)
                    .frame(width: 90, height: 110)
                    .clipped()
                    .onChange(of: hours) { _, _ in
                        HapticManager.rigidTick()
                    }
                }

                Text(":")
                    .font(BrandTheme.roundedMetricFont(size: 26, weight: .bold))
                    .foregroundStyle(BrandTheme.textSecondary)
                    .padding(.horizontal, 8)

                // Minutes Wheel
                VStack(spacing: 2) {
                    Picker("Minutes", selection: $minutes) {
                        ForEach(minuteOptions, id: \.self) { m in
                            Text(String(format: "%02d m", m))
                                .font(BrandTheme.roundedMetricFont(size: 22, weight: .semibold))
                                .foregroundStyle(BrandTheme.textPrimary)
                                .tag(m)
                        }
                    }
                    .pickerStyle(.wheel)
                    .frame(width: 90, height: 110)
                    .clipped()
                    .onChange(of: minutes) { _, _ in
                        HapticManager.rigidTick()
                    }
                }
            }
            .padding(.vertical, 4)
        }
        .frame(maxWidth: .infinity)
        .telemetryCard(padding: 18, cornerRadius: 24)
    }

    // MARK: - Category & Direction Selectors
    private var controlsCard: some View {
        VStack(spacing: 16) {
            // Category Selector (Work vs Relax)
            HStack(spacing: 12) {
                categoryButton(
                    title: "WORK",
                    icon: "briefcase.fill",
                    color: BrandTheme.workGreen,
                    selectedInk: selectedInk(for: .work),
                    isSelected: selectedClass == .work
                ) {
                    HapticManager.selection()
                    selectedClass = .work
                    if !workCategories.contains(selectedCategory) {
                        selectedCategory = workCategories[0]
                        reasonNote = workCategories[0]
                    }
                }

                categoryButton(
                    title: "RELAX",
                    icon: "cup.and.saucer.fill",
                    color: BrandTheme.alertRed,
                    selectedInk: selectedInk(for: .relax),
                    isSelected: selectedClass == .relax
                ) {
                    HapticManager.selection()
                    selectedClass = .relax
                    if !relaxCategories.contains(selectedCategory) {
                        selectedCategory = relaxCategories[0]
                        reasonNote = relaxCategories[0]
                    }
                }
            }

            // Specific Sub-Category Pills
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    let categories = selectedClass == .work ? workCategories : relaxCategories
                    ForEach(categories, id: \.self) { cat in
                        let isSelected = (selectedCategory == cat)
                        Button {
                            HapticManager.selection()
                            selectedCategory = cat
                            reasonNote = cat
                        } label: {
                            Text(cat)
                                .font(BrandTheme.captionFont(size: 12, weight: isSelected ? .bold : .medium))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .foregroundStyle(isSelected ? selectedInk(for: selectedClass) : BrandTheme.textSecondary)
                                .background(
                                    Capsule().fill(
                                        isSelected
                                            ? (selectedClass == .work ? BrandTheme.workGreen : BrandTheme.alertRed)
                                            : BrandTheme.raisedSurface
                                    )
                                )
                                .overlay(
                                    Capsule().strokeBorder(
                                        isSelected ? Color.white.opacity(0.2) : BrandTheme.cardBorder,
                                        lineWidth: 0.5
                                    )
                                )
                        }
                        .buttonStyle(PressStyle(scaleAmount: 0.95))
                    }
                }
            }

            // Direction (Add vs Subtract)
            Picker("Direction", selection: $isAddition) {
                Text("Add Time (+)").tag(true)
                Text("Subtract Time (−)").tag(false)
            }
            .pickerStyle(.segmented)
            .onChange(of: isAddition) { _, _ in
                HapticManager.selection()
            }

            // Session date. Large text puts the label above the date button, which shows the date.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    sessionDateIcon
                    VStack(alignment: .leading, spacing: 2) {
                        sessionDateLabel
                        Text(selectedDate.formatted(date: .abbreviated, time: .omitted))
                            .font(BrandTheme.displayFont(size: 14, weight: .bold))
                            .foregroundStyle(BrandTheme.textPrimary)
                            .lineLimit(1)
                    }
                    Spacer()
                    sessionDatePicker
                }
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        sessionDateIcon
                        sessionDateLabel
                    }
                    sessionDatePicker
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(BrandTheme.raisedSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(BrandTheme.cardBorder, lineWidth: 0.5)
            )

            // Optional Note
            TextField("Note (optional)", text: $reasonNote)
                .font(BrandTheme.captionFont(size: 14))
                .padding(12)
                .foregroundStyle(BrandTheme.textPrimary)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(BrandTheme.raisedSurface)
                )
        }
        .telemetryCard(padding: 18, cornerRadius: 24)
    }

    private var sessionDateIcon: some View {
        Image(systemName: "clock.badge.checkmark")
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(BrandTheme.accentBlue)
    }

    private var sessionDateLabel: some View {
        Text("SESSION DATE")
            .font(BrandTheme.secondaryFont(size: 10, weight: .bold))
            .tracking(0.8)
            .foregroundStyle(BrandTheme.textSecondary)
            .lineLimit(1)
    }

    private var sessionDatePicker: some View {
        DatePicker("", selection: $selectedDate, in: ...Date(), displayedComponents: [.date])
            .labelsHidden()
            .tint(BrandTheme.accentBlue)
    }

    /// Text on work green follows the design rule. Relax red keeps white.
    private func selectedInk(for category: AdjustableClass) -> Color {
        category == .work ? BalanceDesign.onAction : BrandTheme.whiteFixed
    }

    private func categoryButton(title: String, icon: String, color: Color, selectedInk: Color, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .bold))
                Text(title)
                    .font(BrandTheme.telemetryFont(size: 13, weight: .bold))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .foregroundStyle(isSelected ? selectedInk : BrandTheme.textSecondary)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isSelected ? color : BrandTheme.raisedSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(isSelected ? Color.white.opacity(0.18) : BrandTheme.cardBorder, lineWidth: 0.5)
            )
        }
        .buttonStyle(PressStyle(scaleAmount: 0.96))
    }

    // MARK: - Action Button
    private var actionButton: some View {
        VStack(spacing: 8) {
            if let validationMessage {
                Text(validationMessage)
                    .font(BrandTheme.captionFont(size: 12, weight: .semibold))
                    .foregroundStyle(BrandTheme.alertRed)
            }

            Button {
                saveAdjustment()
            } label: {
                Text(editingAdjustmentID == nil ? "Log Session" : "Update Record")
                    .font(BrandTheme.displayFont(size: 16, weight: .bold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .foregroundStyle(BalanceDesign.onAction)
                    .background(Capsule().fill(BrandTheme.accentBlue))
            }
            .buttonStyle(PressStyle(scaleAmount: 0.96))
        }
    }

    // MARK: - Existing Logged Records
    private var existingAdjustmentsList: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Logged Records")
                .font(BrandTheme.displayFont(size: 14, weight: .bold))
                .tracking(0.5)
                .foregroundStyle(BrandTheme.textSecondary)
                .padding(.top, 4)

            VStack(spacing: 8) {
                ForEach(store.activeAdjustments) { item in
                    let isWork = item.classification == .work
                    HStack(spacing: 12) {
                        Image(systemName: isWork ? "briefcase.fill" : "cup.and.saucer.fill")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(isWork ? BrandTheme.workGreen : BrandTheme.alertRed)
                            .frame(width: 32, height: 32)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(isWork ? BrandTheme.workGreen.opacity(0.12) : BrandTheme.alertRed.opacity(0.12))
                            )

                        VStack(alignment: .leading, spacing: 2) {
                            Text(DurationFormatting.signedHoursMinutes(minutes: item.signedMinutes))
                                .font(BrandTheme.roundedMetricFont(size: 15, weight: .bold))
                                .foregroundStyle(BrandTheme.textPrimary)

                            Text("\(item.localDate.startDate(in: store.activeCalendar).formatted(.dateTime.month(.abbreviated).day())) · \(item.reason.isEmpty ? item.classification.displayName : item.reason)")
                                .font(BrandTheme.captionFont(size: 12, weight: .regular))
                                .foregroundStyle(BrandTheme.textSecondary)
                                .lineLimit(1)
                        }

                        Spacer()

                        Button {
                            HapticManager.selection()
                            loadForEditing(item)
                        } label: {
                            Image(systemName: "pencil")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(BrandTheme.accentBlue)
                                .frame(width: 30, height: 30)
                        }

                        Button {
                            HapticManager.mediumImpact()
                            adjustmentPendingDelete = item
                        } label: {
                            Image(systemName: "trash")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(BrandTheme.alertRed)
                                .frame(width: 30, height: 30)
                        }
                    }
                    .padding(12)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(BrandTheme.surfaceGraphite)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(BrandTheme.cardBorder, lineWidth: 0.5)
                    )
                }
            }
        }
    }

    // MARK: - Helpers
    private func saveAdjustment() {
        let totalMinutes = hours * 60 + minutes
        guard totalMinutes >= 5 else {
            validationMessage = "Enter at least 5 minutes."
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
        HapticManager.success()
        store.addOrUpdateAdjustment(record)
        resetForm()
        dismiss()
    }

    private func loadForEditing(_ item: ManualAdjustment) {
        editingAdjustmentID = item.id
        selectedDate = item.localDate.startDate(in: store.activeCalendar)
        selectedClass = item.classification
        isAddition = item.signedDurationSeconds >= 0
        let absMins = abs(item.signedMinutes)
        hours = absMins / 60
        minutes = absMins % 60
        reasonNote = item.reason
        if workCategories.contains(item.reason) || relaxCategories.contains(item.reason) {
            selectedCategory = item.reason
        }
        validationMessage = nil
    }

    private func resetForm() {
        editingAdjustmentID = nil
        hours = 0
        minutes = 30
        selectedCategory = selectedClass == .work ? "Deep Work" : "Break / Nap"
        reasonNote = selectedCategory
        validationMessage = nil
    }
}
