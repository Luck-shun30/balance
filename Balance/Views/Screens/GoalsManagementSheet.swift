import SwiftUI
#if canImport(UserNotifications)
import UserNotifications
#endif

public struct GoalsManagementSheet: View {
    @EnvironmentObject private var store: AppDataStore
    @Environment(\.dismiss) private var dismiss

    @State private var editingGoalType: GoalType = .dailyWorkTarget
    @State private var workHours: Int = 3
    @State private var workMinutesPart: Int = 6
    @State private var relaxHours: Int = 1
    @State private var relaxMinutesPart: Int = 30
    @State private var minRatio: Double = 1.5
    @State private var maxRatio: Double = 3.0
    @State private var reminderEnabled: Bool = false
    @State private var validationError: String?
    @State private var goalPendingDelete: Goal?
    @State private var notificationStatusNote: String?

    public init() {}

    public var body: some View {
        NavigationStack {
            ZStack {
                BrandTheme.canvasMidnight.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: BrandTheme.spacingLG) {
                        // Non-blocking Insight Promise
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: "hand.raised.slash.fill")
                                .foregroundStyle(BrandTheme.workGreen)
                                .padding(.top, 2)
                            Text("Goals are personal targets for insight only. They never block apps, interrupt sessions, or change iOS Screen Time limits.")
                                .font(.caption)
                                .foregroundStyle(BrandTheme.textSecondary)
                        }
                        .graphiteCard(padding: 14)

                        // Existing Active & Paused Goals
                        VStack(alignment: .leading, spacing: BrandTheme.spacingSM) {
                            Text("Configured Goals")
                                .font(.headline.weight(.semibold))
                                .foregroundStyle(BrandTheme.textPrimary)
                                .accessibilityAddTraits(.isHeader)

                            if store.goals.isEmpty {
                                Text("No goals configured yet. Use the form below to create a target.")
                                    .font(.caption)
                                    .foregroundStyle(BrandTheme.textSecondary)
                                    .padding(.vertical, 8)
                            } else {
                                ForEach(store.goals) { goal in
                                    configuredGoalRow(goal)
                                }
                            }
                        }

                        // Editor Card
                        goalEditorCard
                    }
                    .padding(.horizontal, BrandTheme.screenGutter)
                    .padding(.vertical, BrandTheme.spacingMD)
                }
            }
            .navigationTitle("Goals")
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
                "Delete Goal?",
                isPresented: Binding(
                    get: { goalPendingDelete != nil },
                    set: { if !$0 { goalPendingDelete = nil } }
                ),
                presenting: goalPendingDelete
            ) { goal in
                Button("Delete Goal", role: .destructive) {
                    store.deleteGoal(id: goal.id)
                    goalPendingDelete = nil
                }
                Button("Cancel", role: .cancel) {
                    goalPendingDelete = nil
                }
            } message: { goal in
                Text("Remove '\(goal.type.title)' (\(goal.targetFormattedSummary))? Your historical activity data is unaffected.")
            }
        }
    }

    private func configuredGoalRow(_ goal: Goal) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: goal.type.symbolName)
                    .foregroundStyle(goal.isActive ? BrandTheme.workGreen : BrandTheme.textSecondary)
                Text(goal.type.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(BrandTheme.textPrimary)
                Spacer()
                Text(goal.isActive ? "ACTIVE" : "PAUSED")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(goal.isActive ? BrandTheme.workGreen : BrandTheme.textSecondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(BrandTheme.raisedSurface))
            }

            Text(goal.targetFormattedSummary)
                .font(.caption.monospacedDigit())
                .foregroundStyle(BrandTheme.textSecondary)

            HStack(spacing: 12) {
                Button {
                    loadGoalIntoEditor(goal)
                } label: {
                    Label("Load into Editor", systemImage: "pencil")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(BrandTheme.workGreen)
                }
                .buttonStyle(.plain)

                Button {
                    store.toggleGoalPause(id: goal.id)
                } label: {
                    Label(goal.isActive ? "Pause" : "Resume", systemImage: goal.isActive ? "pause.circle" : "play.circle")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(BrandTheme.textPrimary)
                }
                .buttonStyle(.plain)

                Spacer()

                Button(role: .destructive) {
                    goalPendingDelete = goal
                } label: {
                    Label("Delete", systemImage: "trash")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(BrandTheme.alertRed)
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 4)
        }
        .graphiteCard(padding: 14, cornerRadius: 16)
    }

    private var goalEditorCard: some View {
        VStack(alignment: .leading, spacing: BrandTheme.spacingMD) {
            Text("Add or Update Goal by Type")
                .font(.headline.weight(.semibold))
                .foregroundStyle(BrandTheme.textPrimary)
                .accessibilityAddTraits(.isHeader)

            Picker("Goal Type", selection: $editingGoalType) {
                ForEach(GoalType.allCases) { gType in
                    Text(gType.title).tag(gType)
                }
            }
            .pickerStyle(.segmented)
            .onChange(of: editingGoalType) { _, _ in
                validationError = nil
            }

            Text(editingGoalType.subtitle)
                .font(.caption)
                .foregroundStyle(BrandTheme.textSecondary)

            switch editingGoalType {
            case .dailyWorkTarget:
                VStack(alignment: .leading, spacing: 8) {
                    Stepper("Hours: \(workHours)h", value: $workHours, in: 0...14)
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(BrandTheme.textPrimary)
                    Stepper("Minutes: \(workMinutesPart)m", value: $workMinutesPart, in: 0...55, step: 5)
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(BrandTheme.textPrimary)
                    Text("Target: \(DurationFormatting.shortHoursMinutes(minutes: workHours * 60 + workMinutesPart)) per day")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(BrandTheme.workGreen)
                }

            case .dailyRelaxCeiling:
                VStack(alignment: .leading, spacing: 8) {
                    Stepper("Hours: \(relaxHours)h", value: $relaxHours, in: 0...12)
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(BrandTheme.textPrimary)
                    Stepper("Minutes: \(relaxMinutesPart)m", value: $relaxMinutesPart, in: 0...55, step: 5)
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(BrandTheme.textPrimary)
                    Text("Daily Ceiling: \(DurationFormatting.shortHoursMinutes(minutes: relaxHours * 60 + relaxMinutesPart)) per day")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(BrandTheme.relaxNeutral)
                }

            case .workToRelaxRatioRange:
                VStack(alignment: .leading, spacing: 8) {
                    Stepper(
                        String(format: "Minimum Ratio: %.1f : 1", minRatio),
                        value: $minRatio,
                        in: 0.2...8.0,
                        step: 0.1
                    )
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(BrandTheme.textPrimary)

                    Stepper(
                        String(format: "Maximum Ratio: %.1f : 1", maxRatio),
                        value: $maxRatio,
                        in: 0.5...10.0,
                        step: 0.1
                    )
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(BrandTheme.textPrimary)
                }
            }

            Toggle(isOn: $reminderEnabled) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Optional Evening Check-in Reminder")
                        .font(.subheadline)
                        .foregroundStyle(BrandTheme.textPrimary)
                    Text("Uses local notification without sensitive app names.")
                        .font(.caption2)
                        .foregroundStyle(BrandTheme.textSecondary)
                }
            }
            .tint(BrandTheme.workGreen)
            .onChange(of: reminderEnabled) { _, enabled in
                if enabled {
                    requestNotificationPermissionIfNeeded()
                }
            }

            if let note = notificationStatusNote {
                Text(note)
                    .font(.caption2)
                    .foregroundStyle(BrandTheme.textSecondary)
            }

            if let validationError {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(BrandTheme.alertRed)
                    Text(validationError)
                        .font(.caption)
                        .foregroundStyle(BrandTheme.alertRed)
                }
            }

            Button {
                saveGoalFromEditor()
            } label: {
                Text("Save Active Goal")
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

    private func loadGoalIntoEditor(_ goal: Goal) {
        editingGoalType = goal.type
        switch goal.type {
        case .dailyWorkTarget:
            workHours = goal.targetMinutes / 60
            workMinutesPart = goal.targetMinutes % 60
        case .dailyRelaxCeiling:
            relaxHours = goal.targetMinutes / 60
            relaxMinutesPart = goal.targetMinutes % 60
        case .workToRelaxRatioRange:
            minRatio = goal.minRatio
            maxRatio = goal.maxRatio
        }
        reminderEnabled = goal.reminderEnabled
        validationError = nil
    }

    private func saveGoalFromEditor() {
        switch editingGoalType {
        case .dailyWorkTarget:
            let mins = workHours * 60 + workMinutesPart
            guard mins >= 10 && mins <= 16 * 60 else {
                validationError = "Work target must be between 10 minutes and 16 hours per day."
                return
            }
            let existingID = store.goals.first(where: { $0.type == .dailyWorkTarget })?.id ?? UUID()
            store.upsertGoal(
                Goal(
                    id: existingID,
                    type: .dailyWorkTarget,
                    targetMinutes: mins,
                    reminderEnabled: reminderEnabled
                )
            )

        case .dailyRelaxCeiling:
            let mins = relaxHours * 60 + relaxMinutesPart
            guard mins >= 5 && mins <= 16 * 60 else {
                validationError = "Relax ceiling must be between 5 minutes and 16 hours per day."
                return
            }
            let existingID = store.goals.first(where: { $0.type == .dailyRelaxCeiling })?.id ?? UUID()
            store.upsertGoal(
                Goal(
                    id: existingID,
                    type: .dailyRelaxCeiling,
                    targetMinutes: mins,
                    reminderEnabled: reminderEnabled
                )
            )

        case .workToRelaxRatioRange:
            guard maxRatio > minRatio else {
                validationError = "Maximum ratio must be strictly greater than minimum ratio."
                return
            }
            let existingID = store.goals.first(where: { $0.type == .workToRelaxRatioRange })?.id ?? UUID()
            store.upsertGoal(
                Goal(
                    id: existingID,
                    type: .workToRelaxRatioRange,
                    minRatio: minRatio,
                    maxRatio: maxRatio,
                    reminderEnabled: reminderEnabled
                )
            )
        }
        validationError = nil
    }

    private func requestNotificationPermissionIfNeeded() {
        #if canImport(UserNotifications)
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { granted, _ in
            Task { @MainActor in
                notificationStatusNote = granted
                    ? "Local evening reflection reminder enabled."
                    : "Notification permission is off in iOS Settings. Goal progress still appears inside the app."
            }
        }
        #endif
    }
}
