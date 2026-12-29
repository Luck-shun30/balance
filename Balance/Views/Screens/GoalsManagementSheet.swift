import SwiftUI
#if canImport(UserNotifications)
import UserNotifications
#endif

public struct GoalsManagementSheet: View {
    @EnvironmentObject private var store: AppDataStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var goalToEdit: Goal? = nil
    @State private var showNewGoalDialog: Bool = false
    @State private var isSelecting = false
    @State private var selectedIDs: Set<UUID> = []
    @State private var confirmBulkDelete = false
    @State private var undoableDeletion: [AppDataStore.DeletedGoal] = []

    public var isModal: Bool

    public init(isModal: Bool = false) {
        self.isModal = isModal
    }

    public var body: some View {
        ZStack(alignment: .bottomTrailing) {
            BrandTheme.canvasMidnight.ignoresSafeArea()

            if store.goals.isEmpty {
                ScrollView {
                    VStack(spacing: 12) {
                        Image(systemName: "target")
                            .font(.system(size: 40))
                            .foregroundStyle(BrandTheme.textSecondary)
                        Text("No Active Targets")
                            .font(BrandTheme.displayFont(size: 18, weight: .bold))
                            .foregroundStyle(BrandTheme.textPrimary)
                        Text("Tap + to create your daily ratio target.")
                            .font(BrandTheme.captionFont(size: 13, weight: .regular))
                            .foregroundStyle(BrandTheme.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 60)
                    .padding(.horizontal, BrandTheme.screenGutter)
                    .padding(.top, BrandTheme.spacingMD)
                }
            } else {
                goalList
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // Sits inside the safe area, so it stays above the floating tab bar.
            if isSelecting {
                bulkActionBar
            } else if !undoableDeletion.isEmpty {
                undoBar
            }
        }
        .navigationTitle("Goals")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            if isSelecting {
                ToolbarItem(placement: .topBarLeading) {
                    Button(allSelected ? "Deselect All" : "Select All") {
                        HapticManager.selection()
                        selectedIDs = allSelected ? [] : Set(store.goals.map(\.id))
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        endSelecting()
                    }
                    .font(BrandTheme.displayFont(size: 15, weight: .semibold))
                    .foregroundStyle(BrandTheme.accentBlue)
                }
            } else {
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 12) {
                        if !store.goals.isEmpty {
                            Button("Select") {
                                beginSelecting()
                            }
                            .font(BrandTheme.displayFont(size: 15, weight: .semibold))
                        }

                        Button {
                            HapticManager.selection()
                            showNewGoalDialog = true
                        } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 16, weight: .semibold))
                        }
                        .accessibilityLabel("Add New Goal")

                        if isModal {
                            Button("Done") {
                                dismiss()
                            }
                            .font(BrandTheme.displayFont(size: 15, weight: .semibold))
                            .foregroundStyle(BrandTheme.accentBlue)
                        }
                    }
                }
            }
        }
        .sheet(item: $goalToEdit) { goal in
            GoalEditorDialogView(existingGoal: goal)
                .environmentObject(store)
        }
        .sheet(isPresented: $showNewGoalDialog) {
            GoalEditorDialogView(existingGoal: nil)
                .environmentObject(store)
        }
        .alert(
            selectedIDs.count == 1 ? "Delete 1 Goal?" : "Delete \(selectedIDs.count) Goals?",
            isPresented: $confirmBulkDelete
        ) {
            Button("Delete", role: .destructive) {
                deleteSelected()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("You can undo this for a few seconds.")
        }
        .onChange(of: store.goals) { _, goals in
            selectedIDs.formIntersection(goals.map(\.id))
            if goals.isEmpty {
                isSelecting = false
            }
        }
        .task(id: undoableDeletion.map(\.goal.id)) {
            guard !undoableDeletion.isEmpty else { return }
            // VoiceOver users need longer to reach the button.
            try? await Task.sleep(for: .seconds(UIAccessibility.isVoiceOverRunning ? 20 : 5))
            guard !Task.isCancelled else { return }
            withAnimation(motion) { undoableDeletion = [] }
        }
    }

    // MARK: - List

    private var goalList: some View {
        List {
            ForEach(store.goals) { goal in
                goalRow(goal)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 6, leading: BrandTheme.screenGutter, bottom: 6, trailing: BrandTheme.screenGutter))
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .contentMargins(.top, BrandTheme.spacingMD - 6, for: .scrollContent)
        .contentMargins(.bottom, 32, for: .scrollContent)
    }

    private func goalRow(_ goal: Goal) -> some View {
        let isSelected = selectedIDs.contains(goal.id)
        // The row content is one VoiceOver element; in select mode the overlay replaces it.
        return HStack(spacing: 12) {
            if isSelecting {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(isSelected ? BrandTheme.accentBlue : BrandTheme.textSecondary)
            }
            configuredGoalCard(goal)
                .contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .accessibilityElement(children: .combine)
        .accessibilityActions {
            if !isSelecting {
                Button("Select") { beginSelecting(goal.id) }
                Button("Delete") { deleteWithUndo(goal) }
            }
        }
        .accessibilityHidden(isSelecting)
        .overlay {
            // In select mode the whole row toggles and the card buttons are covered.
            if isSelecting {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { toggleSelection(goal.id) }
                    .accessibilityElement()
                    .accessibilityLabel("\(goal.type.title), \(goal.targetFormattedSummary), \(goal.isActive ? "active" : "paused")")
                    .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
                    .accessibilityAction { toggleSelection(goal.id) }
            }
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            if !isSelecting {
                Button(role: .destructive) {
                    deleteWithUndo(goal)
                } label: {
                    Label("Delete", systemImage: "trash")
                }
                // The app-wide accent would otherwise turn this blue.
                .tint(BrandTheme.alertRed)
            }
        }
        .contextMenu {
            if !isSelecting {
                Button {
                    goalToEdit = goal
                } label: {
                    Label("Edit", systemImage: "pencil")
                }
                Button {
                    beginSelecting(goal.id)
                } label: {
                    Label("Select", systemImage: "checkmark.circle")
                }
                Button(role: .destructive) {
                    deleteWithUndo(goal)
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            }
        }
    }

    // MARK: - Bottom Bars

    private var bulkActionBar: some View {
        Button(role: .destructive) {
            confirmBulkDelete = true
        } label: {
            Label("Delete (\(selectedIDs.count))", systemImage: "trash")
                .font(BrandTheme.displayFont(size: 15, weight: .bold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .foregroundStyle(Color.white)
                .background(Capsule().fill(BrandTheme.alertRed))
        }
        .buttonStyle(PressStyle())
        .disabled(selectedIDs.isEmpty)
        .opacity(selectedIDs.isEmpty ? 0.4 : 1)
        .padding(.horizontal, BrandTheme.screenGutter)
        .padding(.vertical, 8)
    }

    private var undoBar: some View {
        HStack {
            Text(undoableDeletion.count == 1 ? "Goal deleted" : "\(undoableDeletion.count) goals deleted")
                .font(BrandTheme.captionFont(size: 13, weight: .semibold))
                .foregroundStyle(BrandTheme.textPrimary)
            Spacer()
            Button("Undo") {
                let deleted = undoableDeletion
                withAnimation(motion) {
                    undoableDeletion = []
                    store.restoreGoals(deleted)
                }
            }
            .font(BrandTheme.displayFont(size: 14, weight: .bold))
            .foregroundStyle(BrandTheme.accentBlue)
        }
        .telemetryCard(padding: 14, cornerRadius: 16)
        .padding(.horizontal, BrandTheme.screenGutter)
        .padding(.vertical, 8)
    }

    // MARK: - Selection & Deletion

    private var motion: Animation? {
        reduceMotion ? nil : .snappy
    }

    private var allSelected: Bool {
        !store.goals.isEmpty && selectedIDs.count == store.goals.count
    }

    private func beginSelecting(_ id: UUID? = nil) {
        HapticManager.mediumImpact()
        withAnimation(motion) {
            selectedIDs = id.map { [$0] } ?? []
            undoableDeletion = []
            isSelecting = true
        }
    }

    private func endSelecting() {
        withAnimation(motion) {
            isSelecting = false
            selectedIDs = []
        }
    }

    private func toggleSelection(_ id: UUID) {
        HapticManager.selection()
        selectedIDs.formSymmetricDifference([id])
    }

    // The store plays the warning haptic for both delete paths.
    private func deleteWithUndo(_ goal: Goal) {
        withAnimation(motion) {
            undoableDeletion = store.deleteGoal(id: goal.id)
        }
        AccessibilityNotification.Announcement("Goal deleted. Undo available.").post()
    }

    private func deleteSelected() {
        withAnimation(motion) {
            undoableDeletion = store.deleteGoals(ids: selectedIDs)
            endSelecting()
        }
    }

    private func configuredGoalCard(_ goal: Goal) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: goal.type.symbolName)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(goal.isActive ? BrandTheme.workGreen : BrandTheme.textSecondary)

                Text(goal.type.title)
                    .font(BrandTheme.displayFont(size: 16, weight: .bold))
                    .foregroundStyle(BrandTheme.textPrimary)

                Spacer()

                Text(goal.isActive ? "ACTIVE" : "PAUSED")
                    .font(BrandTheme.telemetryFont(size: 10, weight: .bold))
                    .foregroundStyle(goal.isActive ? BrandTheme.workGreen : BrandTheme.textSecondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(BrandTheme.raisedSurface))
            }

            Text(goal.targetFormattedSummary)
                .font(BrandTheme.roundedMetricFont(size: 20, weight: .bold))
                .foregroundStyle(BrandTheme.textPrimary)

            if goal.reminderEnabled && goal.isActive {
                HStack(spacing: 6) {
                    Image(systemName: "bell.badge.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(BrandTheme.accentBlue)
                    Text("Daily reminder at \(formattedReminderTime(hour: goal.reminderHour, minute: goal.reminderMinute))")
                        .font(BrandTheme.captionFont(size: 12, weight: .medium))
                        .foregroundStyle(BrandTheme.textSecondary)
                }
            }

            HStack(spacing: 12) {
                // Edit Button opening separate dialog
                Button {
                    HapticManager.selection()
                    goalToEdit = goal
                } label: {
                    // Not Label: inside a List it reserves a wide icon column.
                    HStack(spacing: 6) { Image(systemName: "pencil"); Text("Edit") }
                        .font(BrandTheme.captionFont(size: 12, weight: .bold))
                        .foregroundStyle(BrandTheme.accentBlue)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(BrandTheme.raisedSurface))
                }
                .buttonStyle(PressStyle(scaleAmount: 0.94))

                Button {
                    HapticManager.selection()
                    store.toggleGoalPause(id: goal.id)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: goal.isActive ? "pause.circle" : "play.circle")
                        Text(goal.isActive ? "Pause" : "Resume")
                    }
                        .font(BrandTheme.captionFont(size: 12, weight: .semibold))
                        .foregroundStyle(BrandTheme.textSecondary)
                }
                .buttonStyle(PressStyle(scaleAmount: 0.94))

                Spacer()
            }
        }
        .telemetryCard(padding: 16, cornerRadius: 20)
    }

    private func formattedReminderTime(hour: Int, minute: Int) -> String {
        var comps = DateComponents()
        comps.hour = hour
        comps.minute = minute
        let date = Calendar.current.date(from: comps) ?? Date()
        return date.formatted(date: .omitted, time: .shortened)
    }
}

// MARK: - Separate Dedicated Dialog Box for Adding or Editing Goals

public struct GoalEditorDialogView: View {
    @EnvironmentObject private var store: AppDataStore
    @Environment(\.dismiss) private var dismiss

    public let existingGoal: Goal?

    @State private var selectedGoalType: GoalType = .dailyWorkTarget
    @State private var workHours: Int = 3
    @State private var workMinutesPart: Int = 0
    @State private var relaxHours: Int = 1
    @State private var relaxMinutesPart: Int = 30
    @State private var minRatio: Double = 1.5
    @State private var maxRatio: Double = 3.0
    @State private var reminderEnabled: Bool = false
    @State private var reminderTime: Date = Calendar.current.date(from: DateComponents(hour: 20, minute: 0)) ?? Date()
    @State private var reminderPermissionDenied: Bool = false
    @State private var validationError: String?

    public init(existingGoal: Goal?) {
        self.existingGoal = existingGoal
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                BrandTheme.canvasMidnight.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: BrandTheme.spacingLG) {
                        // Type Picker
                        Picker("Type", selection: $selectedGoalType) {
                            ForEach(GoalType.allCases) { gType in
                                Text(gType.shortTitle).tag(gType)
                            }
                        }
                        .pickerStyle(.segmented)
                        .onChange(of: selectedGoalType) { _, _ in
                            validationError = nil
                        }

                        // Target Value Clock Drum Wheel Picker Box
                        VStack(alignment: .leading, spacing: 14) {
                            switch selectedGoalType {
                            case .dailyWorkTarget:
                                HStack {
                                    Text("DAILY WORK TARGET")
                                        .font(BrandTheme.secondaryFont(size: 11, weight: .bold))
                                        .tracking(0.8)
                                        .foregroundStyle(BrandTheme.workGreen)
                                    Spacer()
                                    Text(DurationFormatting.shortHoursMinutes(minutes: workHours * 60 + workMinutesPart))
                                        .font(BrandTheme.roundedMetricFont(size: 18, weight: .bold))
                                        .foregroundStyle(BrandTheme.textPrimary)
                                }

                                HStack(spacing: 12) {
                                    Picker("Hours", selection: $workHours) {
                                        ForEach(0...14, id: \.self) { h in
                                            Text("\(h)h")
                                                .font(BrandTheme.roundedMetricFont(size: 20, weight: .bold))
                                                .foregroundStyle(BrandTheme.textPrimary)
                                                .tag(h)
                                        }
                                    }
                                    .pickerStyle(.wheel)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 110)
                                    .clipped()
                                    .onChange(of: workHours) { _, _ in HapticManager.rigidTick() }

                                    Picker("Minutes", selection: $workMinutesPart) {
                                        ForEach(minuteOptions, id: \.self) { m in
                                            Text(String(format: "%02dm", m))
                                                .font(BrandTheme.roundedMetricFont(size: 20, weight: .bold))
                                                .foregroundStyle(BrandTheme.textPrimary)
                                                .tag(m)
                                        }
                                    }
                                    .pickerStyle(.wheel)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 110)
                                    .clipped()
                                    .onChange(of: workMinutesPart) { _, _ in HapticManager.rigidTick() }
                                }

                            case .dailyRelaxCeiling:
                                HStack {
                                    Text("DAILY RELAX CEILING")
                                        .font(BrandTheme.secondaryFont(size: 11, weight: .bold))
                                        .tracking(0.8)
                                        .foregroundStyle(BrandTheme.alertRed)
                                    Spacer()
                                    Text(DurationFormatting.shortHoursMinutes(minutes: relaxHours * 60 + relaxMinutesPart))
                                        .font(BrandTheme.roundedMetricFont(size: 18, weight: .bold))
                                        .foregroundStyle(BrandTheme.textPrimary)
                                }

                                HStack(spacing: 12) {
                                    Picker("Hours", selection: $relaxHours) {
                                        ForEach(0...12, id: \.self) { h in
                                            Text("\(h)h")
                                                .font(BrandTheme.roundedMetricFont(size: 20, weight: .bold))
                                                .foregroundStyle(BrandTheme.textPrimary)
                                                .tag(h)
                                        }
                                    }
                                    .pickerStyle(.wheel)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 110)
                                    .clipped()
                                    .onChange(of: relaxHours) { _, _ in HapticManager.rigidTick() }

                                    Picker("Minutes", selection: $relaxMinutesPart) {
                                        ForEach(minuteOptions, id: \.self) { m in
                                            Text(String(format: "%02dm", m))
                                                .font(BrandTheme.roundedMetricFont(size: 20, weight: .bold))
                                                .foregroundStyle(BrandTheme.textPrimary)
                                                .tag(m)
                                        }
                                    }
                                    .pickerStyle(.wheel)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 110)
                                    .clipped()
                                    .onChange(of: relaxMinutesPart) { _, _ in HapticManager.rigidTick() }
                                }

                            case .workToRelaxRatioRange:
                                HStack {
                                    Text("ALLOWED RATIO RANGE")
                                        .font(BrandTheme.secondaryFont(size: 11, weight: .bold))
                                        .tracking(0.8)
                                        .foregroundStyle(BrandTheme.accentBlue)
                                    Spacer()
                                    Text(String(format: "%.1f : 1 — %.1f : 1", minRatio, maxRatio))
                                        .font(BrandTheme.roundedMetricFont(size: 16, weight: .bold))
                                        .foregroundStyle(BrandTheme.textPrimary)
                                }

                                HStack(spacing: 12) {
                                    Picker("Min Ratio", selection: $minRatio) {
                                        ForEach(Array(stride(from: 0.5, through: 6.0, by: 0.1)), id: \.self) { r in
                                            Text(String(format: "%.1f : 1", r))
                                                .font(BrandTheme.roundedMetricFont(size: 17, weight: .bold))
                                                .foregroundStyle(BrandTheme.textPrimary)
                                                .tag(r)
                                        }
                                    }
                                    .pickerStyle(.wheel)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 110)
                                    .clipped()
                                    .onChange(of: minRatio) { _, _ in HapticManager.rigidTick() }

                                    Picker("Max Ratio", selection: $maxRatio) {
                                        ForEach(Array(stride(from: 1.0, through: 8.0, by: 0.1)), id: \.self) { r in
                                            Text(String(format: "%.1f : 1", r))
                                                .font(BrandTheme.roundedMetricFont(size: 17, weight: .bold))
                                                .foregroundStyle(BrandTheme.textPrimary)
                                                .tag(r)
                                        }
                                    }
                                    .pickerStyle(.wheel)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 110)
                                    .clipped()
                                    .onChange(of: maxRatio) { _, _ in HapticManager.rigidTick() }
                                }
                            }
                        }
                        .telemetryCard()

                        VStack(alignment: .leading, spacing: 12) {
                            Toggle("Daily Reminder", isOn: $reminderEnabled)
                                .font(BrandTheme.displayFont(size: 15, weight: .semibold))
                                .foregroundStyle(BrandTheme.textPrimary)
                                .tint(BrandTheme.accentBlue)
                                .onChange(of: reminderEnabled) { _, enabled in
                                    guard enabled else {
                                        reminderPermissionDenied = false
                                        return
                                    }
                                    checkReminderPermission()
                                }

                            if reminderEnabled {
                                Divider().overlay(BrandTheme.divider)
                                DatePicker(
                                    "Reminder Time",
                                    selection: $reminderTime,
                                    displayedComponents: .hourAndMinute
                                )
                                .font(BrandTheme.captionFont(size: 14, weight: .medium))
                                .foregroundStyle(BrandTheme.textPrimary)

                                if reminderPermissionDenied {
                                    Text("Notifications are disabled for Moiety in iOS Settings. Enable them to receive daily reminders.")
                                        .font(BrandTheme.captionFont(size: 11, weight: .medium))
                                        .foregroundStyle(BrandTheme.alertRed)
                                }
                            }
                        }
                        .telemetryCard(padding: 16, cornerRadius: 18)

                        if let validationError {
                            Text(validationError)
                                .font(BrandTheme.captionFont(size: 12, weight: .semibold))
                                .foregroundStyle(BrandTheme.alertRed)
                        }

                        Button {
                            saveGoal()
                        } label: {
                            Text(existingGoal != nil ? "Save Changes" : "Create Target")
                                .font(BrandTheme.displayFont(size: 15, weight: .bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .foregroundStyle(BalanceDesign.onAction)
                                .background(Capsule().fill(BrandTheme.accentBlue))
                        }
                        .buttonStyle(PressStyle())
                    }
                    .padding(.horizontal, BrandTheme.screenGutter)
                    .padding(.vertical, BrandTheme.spacingMD)
                }
            }
            .navigationTitle(existingGoal != nil ? "Edit Goal" : "New Goal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .foregroundStyle(BrandTheme.textSecondary)
                }
            }
            .onAppear {
                if let goal = existingGoal {
                    selectedGoalType = goal.type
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
                    reminderTime = Calendar.current.date(
                        from: DateComponents(hour: goal.reminderHour, minute: goal.reminderMinute)
                    ) ?? reminderTime
                    if goal.reminderEnabled {
                        checkReminderPermission()
                    }
                }
            }
        }
    }

    private func checkReminderPermission() {
        #if canImport(UserNotifications)
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            DispatchQueue.main.async {
                switch settings.authorizationStatus {
                case .denied:
                    reminderPermissionDenied = true
                case .notDetermined:
                    center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
                        DispatchQueue.main.async {
                            reminderPermissionDenied = !granted
                        }
                    }
                default:
                    reminderPermissionDenied = false
                }
            }
        }
        #endif
    }

    private func saveGoal() {
        let timeComps = Calendar.current.dateComponents([.hour, .minute], from: reminderTime)
        let remHour = timeComps.hour ?? 20
        let remMinute = timeComps.minute ?? 0

        switch selectedGoalType {
        case .dailyWorkTarget:
            let mins = workHours * 60 + workMinutesPart
            guard mins >= 10 else {
                validationError = "Minimum 10 minutes required."
                return
            }
            let goalId = existingGoal?.id ?? UUID()
            save(Goal(
                id: goalId,
                type: .dailyWorkTarget,
                targetMinutes: mins,
                reminderEnabled: reminderEnabled,
                reminderHour: remHour,
                reminderMinute: remMinute
            ))

        case .dailyRelaxCeiling:
            let mins = relaxHours * 60 + relaxMinutesPart
            guard mins >= 5 else {
                validationError = "Minimum 5 minutes required."
                return
            }
            let goalId = existingGoal?.id ?? UUID()
            save(Goal(
                id: goalId,
                type: .dailyRelaxCeiling,
                targetMinutes: mins,
                reminderEnabled: reminderEnabled,
                reminderHour: remHour,
                reminderMinute: remMinute
            ))

        case .workToRelaxRatioRange:
            guard maxRatio > minRatio else {
                validationError = "Max ratio must exceed min ratio."
                return
            }
            let goalId = existingGoal?.id ?? UUID()
            save(Goal(
                id: goalId,
                type: .workToRelaxRatioRange,
                minRatio: minRatio,
                maxRatio: maxRatio,
                reminderEnabled: reminderEnabled,
                reminderHour: remHour,
                reminderMinute: remMinute
            ))
        }

        HapticManager.success()
        dismiss()
    }

    /// Five-minute steps, plus the exact minutes of the goal being edited. Without them the
    /// wheel shows 3h 00m for a 3h 06m goal, and saving keeps the 6 hidden minutes.
    private var minuteOptions: [Int] {
        let saved = existingGoal.map { $0.targetMinutes % 60 } ?? 0
        return Set(stride(from: 0, through: 55, by: 5)).union([saved]).sorted()
    }

    /// Saves over the goal being edited. A paused goal stays paused, and the start date is kept.
    private func save(_ goal: Goal) {
        var goal = goal
        if let existingGoal {
            goal.pausedAt = existingGoal.pausedAt
            goal.effectiveFrom = existingGoal.effectiveFrom
        }
        store.upsertGoal(goal)
    }
}
