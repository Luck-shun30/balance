import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

public struct SettingsScreen: View {
    @EnvironmentObject private var store: AppDataStore
    @EnvironmentObject private var screenTimeService: ScreenTimeAuthorizationService

    public var onOpenAppClassification: () -> Void
    public var onOpenGoals: () -> Void
    public var onOpenManualAdjustments: () -> Void

    @State private var showDeleteAllConfirmation: Bool = false
    @State private var showExportSheet: Bool = false
    @State private var showWidgetPreviewSheet: Bool = false
    @State private var selectedExportFormat: ExportFileFormat = .json
    @State private var exportedFileURL: URL?

    public init(
        onOpenAppClassification: @escaping () -> Void,
        onOpenGoals: @escaping () -> Void,
        onOpenManualAdjustments: @escaping () -> Void
    ) {
        self.onOpenAppClassification = onOpenAppClassification
        self.onOpenGoals = onOpenGoals
        self.onOpenManualAdjustments = onOpenManualAdjustments
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: BrandTheme.spacingLG) {
                Text("Settings")
                    .font(.largeTitle.weight(.semibold))
                    .foregroundStyle(BrandTheme.textPrimary)
                    .accessibilityAddTraits(.isHeader)

                // 1. Screen Time Access & Entitlement Status
                screenTimePermissionSection

                // 2. Data Mode & Insight Shortcuts
                dataModeAndShortcutsSection

                // 3. Widget Defaults & Privacy Mode
                widgetDefaultsSection

                // 4. Appearance, Calendar & Refresh Behavior
                appearanceAndRefreshSection

                // 5. Local Data Export & Deletion
                exportAndDeleteSection

                // 6. Privacy, Threat Model & About Disclosures
                privacyAndAboutSection

                Spacer(minLength: 88)
            }
            .padding(.horizontal, BrandTheme.screenGutter)
            .padding(.top, BrandTheme.spacingMD)
        }
        .background(BrandTheme.canvasMidnight.ignoresSafeArea())
        .alert("Delete All Local App Data?", isPresented: $showDeleteAllConfirmation) {
            Button("Delete Local Data", role: .destructive) {
                store.deleteAllLocalData()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This permanently removes your saved classifications, goals, and manual adjustments on this device. System Screen Time records in iOS are never modified.")
        }
        .sheet(isPresented: $showExportSheet) {
            exportDisclosureModal
        }
        .sheet(isPresented: $showWidgetPreviewSheet) {
            WidgetPreviewSheet()
                .environmentObject(store)
        }
    }

    // MARK: - 1. Screen Time Access Section

    private var screenTimePermissionSection: some View {
        VStack(alignment: .leading, spacing: BrandTheme.spacingMD) {
            HStack {
                Label("Screen Time Access", systemImage: "hourglass")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(BrandTheme.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text(store.permissionState.displayTitle)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(store.permissionState == .authorized ? BrandTheme.workGreen : BrandTheme.relaxNeutral)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(BrandTheme.raisedSurface))
            }

            Text(store.permissionState.userGuidance)
                .font(.caption)
                .foregroundStyle(BrandTheme.textSecondary)

            if let diag = screenTimeService.lastDiagnosticMessage {
                Text(diag)
                    .font(.caption2)
                    .foregroundStyle(BrandTheme.textSecondary)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(BrandTheme.raisedSurface)
                    )
            }

            HStack(spacing: 10) {
                Button {
                    Task {
                        await screenTimeService.requestIndividualAuthorization(store: store)
                    }
                } label: {
                    Label("Request / Verify Access", systemImage: "checkmark.shield")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(BrandTheme.midnightFixed)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(Capsule().fill(BrandTheme.workGreen))
                }
                .buttonStyle(.plain)

                #if canImport(UIKit)
                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                } label: {
                    Label("Open iOS Settings", systemImage: "arrow.up.forward.app")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(BrandTheme.textPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(Capsule().fill(BrandTheme.raisedSurface))
                        .overlay(Capsule().strokeBorder(BrandTheme.divider, lineWidth: 1))
                }
                .buttonStyle(.plain)
                #endif
            }

            Button {
                store.restartOnboarding()
            } label: {
                Label("Re-run Setup & Onboarding Guide", systemImage: "arrow.counterclockwise")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(BrandTheme.textSecondary)
            }
            .buttonStyle(.plain)
            .padding(.top, 2)
        }
        .graphiteCard()
    }

    // MARK: - 2. Data Source Mode & Shortcuts

    private var dataModeAndShortcutsSection: some View {
        VStack(alignment: .leading, spacing: BrandTheme.spacingMD) {
            Text("Data Source & Classification")
                .font(.headline.weight(.semibold))
                .foregroundStyle(BrandTheme.textPrimary)
                .accessibilityAddTraits(.isHeader)

            settingsActionRow(
                title: "Manage App Classes",
                subtitle: "\(store.classifications.count) configured apps & categories",
                symbol: "square.grid.2x2.fill",
                action: onOpenAppClassification
            )

            Divider().overlay(BrandTheme.divider)

            settingsActionRow(
                title: "Manage Goals",
                subtitle: "\(store.goals.filter(\.isActive).count) active personal target(s)",
                symbol: "target",
                action: onOpenGoals
            )

            Divider().overlay(BrandTheme.divider)

            settingsActionRow(
                title: "Manual Adjustments",
                subtitle: "\(store.activeAdjustments.count) signed adjustment record(s)",
                symbol: "plus.forwardslash.minus",
                action: onOpenManualAdjustments
            )
        }
        .graphiteCard()
    }

    // MARK: - 3. Widget Defaults & Privacy Display

    private var widgetDefaultsSection: some View {
        VStack(alignment: .leading, spacing: BrandTheme.spacingMD) {
            Label("Widget Defaults & Privacy", systemImage: "rectangle.3.group")
                .font(.headline.weight(.semibold))
                .foregroundStyle(BrandTheme.textPrimary)
                .accessibilityAddTraits(.isHeader)

            VStack(alignment: .leading, spacing: 6) {
                Text("Medium / Large Widget Trend View")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(BrandTheme.textSecondary)
                Picker("Widget Trend", selection: Binding(
                    get: { store.preferences.widgetRangePreference },
                    set: { newVal in
                        store.preferences.widgetRangePreference = newVal
                        store.persistAndSync()
                    }
                )) {
                    ForEach(WidgetRangePreference.allCases) { item in
                        Text(item.displayName).tag(item)
                    }
                }
                .pickerStyle(.segmented)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Home & Lock Screen Privacy Display")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(BrandTheme.textSecondary)

                Picker("Widget Privacy", selection: Binding(
                    get: { store.preferences.widgetPrivacyMode },
                    set: { newVal in
                        store.preferences.widgetPrivacyMode = newVal
                        store.persistAndSync()
                    }
                )) {
                    Text("Full").tag(WidgetPrivacyMode.full)
                    Text("Summary Only").tag(WidgetPrivacyMode.summaryOnly)
                    Text("Hidden Values").tag(WidgetPrivacyMode.hiddenValues)
                }
                .pickerStyle(.segmented)

                Text(store.preferences.widgetPrivacyMode.displayName)
                    .font(.caption2)
                    .foregroundStyle(BrandTheme.textSecondary)
            }

            Divider().overlay(BrandTheme.divider)

            settingsActionRow(
                title: "Preview Small, Medium & Large Widgets",
                subtitle: "Inspect widget sizes, privacy modes & stale states",
                symbol: "square.grid.3x1.below.line.grid.1x2",
                action: { showWidgetPreviewSheet = true }
            )
        }
        .graphiteCard()
    }

    // MARK: - 4. Appearance, Calendar & Refresh Behavior

    private var appearanceAndRefreshSection: some View {
        VStack(alignment: .leading, spacing: BrandTheme.spacingMD) {
            Label("Appearance & Refresh", systemImage: "paintbrush")
                .font(.headline.weight(.semibold))
                .foregroundStyle(BrandTheme.textPrimary)
                .accessibilityAddTraits(.isHeader)

            VStack(alignment: .leading, spacing: 6) {
                Text("Theme Appearance")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(BrandTheme.textSecondary)
                Picker("Appearance", selection: Binding(
                    get: { store.preferences.appearance },
                    set: { newVal in
                        store.preferences.appearance = newVal
                        store.persistAndSync()
                    }
                )) {
                    ForEach(AppearancePreference.allCases) { pref in
                        Text(pref.displayName).tag(pref)
                    }
                }
                .pickerStyle(.segmented)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("First Day of Week")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(BrandTheme.textSecondary)
                Picker("Week Start", selection: Binding(
                    get: { store.preferences.weekStartWeekday },
                    set: { newVal in
                        store.preferences.weekStartWeekday = newVal
                        store.persistAndSync()
                    }
                )) {
                    Text("Monday").tag(2)
                    Text("Sunday").tag(1)
                }
                .pickerStyle(.segmented)
            }

            Toggle(isOn: Binding(
                get: { store.preferences.hapticsEnabled },
                set: { newVal in
                    store.preferences.hapticsEnabled = newVal
                    store.persistAndSync()
                }
            )) {
                Text("Subtle Haptic Feedback")
                    .font(.subheadline)
                    .foregroundStyle(BrandTheme.textPrimary)
            }
            .tint(BrandTheme.workGreen)

            Toggle(isOn: Binding(
                get: { store.preferences.excludeFromBackup },
                set: { newVal in
                    store.preferences.excludeFromBackup = newVal
                    store.persistAndSync()
                }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Exclude Activity Store from iCloud/Device Backups")
                        .font(.subheadline)
                        .foregroundStyle(BrandTheme.textPrimary)
                    Text("Keeps local activity files strictly tied to this physical device.")
                        .font(.caption2)
                        .foregroundStyle(BrandTheme.textSecondary)
                }
            }
            .tint(BrandTheme.workGreen)

            Divider().overlay(BrandTheme.divider)

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Report Freshness State")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(BrandTheme.textPrimary)
                    Text(store.refreshState.isStale() ? "Currently marked Stale" : "Fresh snapshot")
                        .font(.caption2)
                        .foregroundStyle(BrandTheme.textSecondary)
                }
                Spacer()
                Button(store.refreshState.isStale() ? "Mark Fresh Now" : "Preview Stale State") {
                    if store.refreshState.isStale() {
                        Task { await store.refreshActivityData() }
                    } else {
                        store.markStaleForInspection()
                    }
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(BrandTheme.workGreen)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Capsule().fill(BrandTheme.raisedSurface))
            }
        }
        .graphiteCard()
    }

    // MARK: - 5. Export & Delete Section

    private var exportAndDeleteSection: some View {
        VStack(alignment: .leading, spacing: BrandTheme.spacingMD) {
            Label("Your On-Device Data", systemImage: "externaldrive.fill.badge.checkmark")
                .font(.headline.weight(.semibold))
                .foregroundStyle(BrandTheme.textPrimary)
                .accessibilityAddTraits(.isHeader)

            Text("Export your local classifications, goals, adjustments, and summarized buckets in a documented format. Exporting is user-initiated and never grants broader Screen Time access.")
                .font(.caption)
                .foregroundStyle(BrandTheme.textSecondary)

            HStack(spacing: 10) {
                Button {
                    selectedExportFormat = .json
                    exportedFileURL = store.writeExportFile(format: .json)
                    showExportSheet = true
                } label: {
                    Label("Export JSON", systemImage: "curlybraces")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(BrandTheme.midnightFixed)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(Capsule().fill(BrandTheme.workGreen))
                }
                .buttonStyle(.plain)

                Button {
                    selectedExportFormat = .csv
                    exportedFileURL = store.writeExportFile(format: .csv)
                    showExportSheet = true
                } label: {
                    Label("Export 30d CSV", systemImage: "tablecells")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(BrandTheme.textPrimary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(Capsule().fill(BrandTheme.raisedSurface))
                        .overlay(Capsule().strokeBorder(BrandTheme.divider, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }

            Divider().overlay(BrandTheme.divider)

            Button(role: .destructive) {
                showDeleteAllConfirmation = true
            } label: {
                HStack {
                    Image(systemName: "trash.fill")
                    Text("Delete All Local App Data")
                        .fontWeight(.semibold)
                    Spacer()
                }
                .font(.subheadline)
                .foregroundStyle(BrandTheme.alertRed)
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(BrandTheme.raisedSurface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(BrandTheme.alertRed.opacity(0.6), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
        }
        .graphiteCard()
    }

    // MARK: - 6. Privacy & About Section

    private var privacyAndAboutSection: some View {
        VStack(alignment: .leading, spacing: BrandTheme.spacingSM) {
            Label("Privacy & Architecture Disclosures", systemImage: "hand.raised.fill")
                .font(.headline.weight(.semibold))
                .foregroundStyle(BrandTheme.textPrimary)
                .accessibilityAddTraits(.isHeader)

            Text("• Zero Accounts or Analytics SDKs: Work / Relax Ratio operates 100% locally with no sign-in, no advertising ID, and no cloud telemetry.\n• App-Group & Backup Protection: Local storage uses completeFileProtectionUntilFirstUserAuthentication. Widget snapshots store only aggregated durations and ratios—never individual app names.\n• Screen Time Entitlement Note: Apple's FamilyControls framework requires the com.apple.developer.family-controls entitlement and a physical iPhone for live system telemetry.")
                .font(.caption)
                .foregroundStyle(BrandTheme.textSecondary)

            HStack {
                Text("Work / Relax Ratio")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(BrandTheme.textPrimary)
                Spacer()
                Text("Version 1.0 (Build 100)")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(BrandTheme.textSecondary)
            }
            .padding(.top, 4)
        }
        .graphiteCard()
    }

    private func settingsActionRow(
        title: String,
        subtitle: String,
        symbol: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(BrandTheme.workGreen)
                    .frame(width: 28, height: 28)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(BrandTheme.raisedSurface)
                    )
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(BrandTheme.textPrimary)
                    Text(subtitle)
                        .font(.caption2)
                        .foregroundStyle(BrandTheme.textSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(BrandTheme.textSecondary)
            }
        }
        .buttonStyle(.plain)
    }

    private var exportDisclosureModal: some View {
        NavigationStack {
            ZStack {
                BrandTheme.canvasMidnight.ignoresSafeArea()
                VStack(alignment: .leading, spacing: BrandTheme.spacingLG) {
                    Text(selectedExportFormat.title)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(BrandTheme.textPrimary)

                    Text("Pre-Export Disclosure:")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(BrandTheme.workGreen)

                    Text(selectedExportFormat.disclosureDescription)
                        .font(.subheadline)
                        .foregroundStyle(BrandTheme.textSecondary)

                    if let exportedFileURL {
                        ShareLink(item: exportedFileURL) {
                            HStack {
                                Image(systemName: "square.and.arrow.up")
                                Text("Share Exported File")
                                    .fontWeight(.bold)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .foregroundStyle(BrandTheme.midnightFixed)
                            .background(
                                RoundedRectangle(cornerRadius: BrandTheme.controlCornerRadius, style: .continuous)
                                    .fill(BrandTheme.workGreen)
                            )
                        }
                    }

                    ScrollView {
                        Text(selectedExportFormat == .json ? store.exportJSONString() : store.exportCSVString())
                            .font(.system(.caption2, design: .monospaced))
                            .foregroundStyle(BrandTheme.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(BrandTheme.surfaceGraphite)
                            )
                    }

                    Spacer()
                }
                .padding(BrandTheme.screenGutter)
            }
            .navigationTitle("Export Preview")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") {
                        showExportSheet = false
                    }
                }
            }
        }
    }
}
