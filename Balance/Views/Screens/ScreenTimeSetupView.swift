import SwiftUI
#if canImport(FamilyControls) && os(iOS)
import FamilyControls
#endif

public struct ScreenTimeSetupView: View {
    @EnvironmentObject private var store: AppDataStore
    @EnvironmentObject private var screenTimeService: ScreenTimeAuthorizationService
    @Environment(\.dismiss) private var dismiss

    @State private var isProcessing: Bool = false
    @State private var showPermissionAlert: Bool = false
    #if canImport(FamilyControls) && os(iOS)
    @State private var showWorkPicker: Bool = false
    @State private var showRelaxPicker: Bool = false
    #endif

    public init() {}

    public var body: some View {
        NavigationStack {
            ZStack {
                BrandTheme.canvasMidnight.ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: BrandTheme.spacingLG) {
                        // MARK: - Hero Emblem & Status
                        heroStatusCard

                        // MARK: - Primary Action & Authorization
                        authorizationActionCard

                        #if canImport(FamilyControls) && os(iOS)
                        // MARK: - Apple FamilyActivityPicker Selection (Optional App Scope)
                        familyActivitySelectionCard
                        #endif

                        // MARK: - Calculation Mode & Live Readout
                        calculationReadoutCard

                        // MARK: - Privacy & Architecture Guarantees
                        privacyGuaranteesCard

                        Spacer(minLength: 40)
                    }
                    .padding(.horizontal, BrandTheme.screenGutter)
                    .padding(.vertical, BrandTheme.spacingMD)
                }
            }
            .navigationTitle("Screen Time")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .font(BrandTheme.displayFont(size: 15, weight: .semibold))
                    .foregroundStyle(BrandTheme.accentBlue)
                }
            }
            .alert("“Balance” Would Like to Access Screen Time", isPresented: $showPermissionAlert) {
                Button("Allow") {
                    HapticManager.success()
                    isProcessing = true
                    Task {
                        await screenTimeService.requestIndividualAuthorization(store: store)
                        isProcessing = false
                    }
                }
                Button("Don't Allow", role: .cancel) {
                    HapticManager.warning()
                    screenTimeService.recordExplicitDenial(into: store)
                }
            } message: {
                Text("Balance uses Screen Time to monitor your classified app activity and calculate your live Work & Relax ratio entirely on-device.")
            }
        }
    }

    // MARK: - Hero Status Card
    private var heroStatusCard: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                statusColor.opacity(0.25),
                                Color.clear
                            ],
                            center: .center,
                            startRadius: 10,
                            endRadius: 60
                        )
                    )
                    .frame(width: 96, height: 96)

                Circle()
                    .fill(.ultraThinMaterial)
                    .frame(width: 68, height: 68)
                    .overlay(
                        Circle()
                            .strokeBorder(statusColor.opacity(0.4), lineWidth: 1)
                    )

                Image(systemName: isAuthorized ? "checkmark.shield.fill" : (store.permissionState == .denied ? "xmark.shield.fill" : "hourglass"))
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(statusColor)
            }

            VStack(spacing: 10) {
                Text("On-Device Screen Time")
                    .font(BrandTheme.displayFont(size: 20, weight: .bold))
                    .foregroundStyle(BrandTheme.textPrimary)

                // Just show the status, whether it's denied or allowed right now
                HStack(spacing: 7) {
                    Text(statusText)
                        .font(BrandTheme.telemetryFont(size: 12, weight: .bold))
                        .tracking(1.0)
                        .foregroundStyle(statusColor)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 7)
                .background(Capsule().fill(BrandTheme.raisedSurface))
                .overlay(
                    Capsule().strokeBorder(statusColor.opacity(0.4), lineWidth: 0.8)
                )
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
        .background(BrandTheme.surfaceGraphite)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(BrandTheme.cardBorder, lineWidth: 0.8)
        )
    }

    // MARK: - Authorization Actions Card
    private var authorizationActionCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("AUTHORIZATION")
                .font(BrandTheme.telemetryFont(size: 11, weight: .bold))
                .tracking(1.0)
                .foregroundStyle(BrandTheme.textSecondary)

            if !isAuthorized {
                Button {
                    HapticManager.mediumImpact()
                    showPermissionAlert = true
                } label: {
                    HStack(spacing: 10) {
                        if isProcessing {
                            ProgressView()
                                .tint(store.permissionState == .denied ? Color.white : BalanceDesign.onAction)
                        } else {
                            Image(systemName: "lock.open.fill")
                                .font(.system(size: 15, weight: .bold))
                        }

                        Text(store.permissionState == .denied ? "REQUEST SCREEN TIME AGAIN" : "AUTHORIZE SCREEN TIME ACCESS")
                            .font(BrandTheme.displayFont(size: 14, weight: .bold))
                            .tracking(0.5)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .foregroundStyle(store.permissionState == .denied ? Color.white : BalanceDesign.onAction)
                    .background(Capsule().fill(store.permissionState == .denied ? BrandTheme.alertRed : BrandTheme.accentBlue))
                }
                .buttonStyle(PressStyle())
                .disabled(isProcessing)
            } else {
                HStack(spacing: 12) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(BrandTheme.workGreen)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Active & Calculating")
                            .font(BrandTheme.displayFont(size: 14, weight: .bold))
                            .foregroundStyle(BrandTheme.textPrimary)

                        Text("Screen Time reports are actively computing your daily ratio.")
                            .font(BrandTheme.captionFont(size: 12, weight: .regular))
                            .foregroundStyle(BrandTheme.textSecondary)
                    }

                    Spacer()

                    Button {
                        HapticManager.selection()
                        Task {
                            await store.refreshActivityData()
                        }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(BrandTheme.accentBlue)
                            .frame(width: 34, height: 34)
                            .background(Circle().fill(BrandTheme.raisedSurface))
                    }
                }
                .padding(14)
                .background(BrandTheme.raisedSurface.opacity(0.6))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
        .padding(16)
        .background(BrandTheme.surfaceGraphite)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(BrandTheme.cardBorder, lineWidth: 0.8)
        )
    }

    #if canImport(FamilyControls) && os(iOS)
    // MARK: - FamilyActivitySelection Pickers
    private var familyActivitySelectionCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("APPLE APP SELECTION")
                .font(BrandTheme.telemetryFont(size: 11, weight: .bold))
                .tracking(1.0)
                .foregroundStyle(BrandTheme.textSecondary)

            Text("Select specific apps and categories from Apple FamilyControls to classify directly into your Work or Relax totals.")
                .font(BrandTheme.captionFont(size: 12, weight: .regular))
                .foregroundStyle(BrandTheme.textSecondary)

            HStack(spacing: 12) {
                // Work Picker Button
                Button {
                    HapticManager.selection()
                    showWorkPicker = true
                } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Image(systemName: "briefcase.fill")
                                .foregroundStyle(BrandTheme.workGreen)
                            Text("Work Apps")
                                .font(BrandTheme.displayFont(size: 13, weight: .bold))
                                .foregroundStyle(BrandTheme.textPrimary)
                            Spacer()
                        }
                        let workCount = screenTimeService.workSelection.applicationTokens.count + screenTimeService.workSelection.categoryTokens.count + screenTimeService.workSelection.webDomainTokens.count
                        Text("\(workCount) selected")
                            .font(BrandTheme.captionFont(size: 11, weight: .medium))
                            .foregroundStyle(BrandTheme.textSecondary)
                    }
                    .padding(12)
                    .background(BrandTheme.raisedSurface)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .familyActivityPicker(isPresented: $showWorkPicker, selection: $screenTimeService.workSelection)
                .onChange(of: screenTimeService.workSelection) { _, _ in
                    screenTimeService.saveSelectionsAndSyncTokens(into: store)
                    screenTimeService.startDailyMonitoring()
                }

                // Relax Picker Button
                Button {
                    HapticManager.selection()
                    showRelaxPicker = true
                } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Image(systemName: "cup.and.saucer.fill")
                                .foregroundStyle(BrandTheme.alertRed)
                            Text("Relax Apps")
                                .font(BrandTheme.displayFont(size: 13, weight: .bold))
                                .foregroundStyle(BrandTheme.textPrimary)
                            Spacer()
                        }
                        let relaxCount = screenTimeService.relaxSelection.applicationTokens.count + screenTimeService.relaxSelection.categoryTokens.count + screenTimeService.relaxSelection.webDomainTokens.count
                        Text("\(relaxCount) selected")
                            .font(BrandTheme.captionFont(size: 11, weight: .medium))
                            .foregroundStyle(BrandTheme.textSecondary)
                    }
                    .padding(12)
                    .background(BrandTheme.raisedSurface)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .familyActivityPicker(isPresented: $showRelaxPicker, selection: $screenTimeService.relaxSelection)
                .onChange(of: screenTimeService.relaxSelection) { _, _ in
                    screenTimeService.saveSelectionsAndSyncTokens(into: store)
                    screenTimeService.startDailyMonitoring()
                }
            }
        }
        .padding(16)
        .background(BrandTheme.surfaceGraphite)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(BrandTheme.cardBorder, lineWidth: 0.8)
        )
    }
    #endif

    // MARK: - Calculation Readout Card
    private var calculationReadoutCard: some View {
        let report = store.todayReport()

        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("CALCULATION TELEMETRY")
                    .font(BrandTheme.telemetryFont(size: 11, weight: .bold))
                    .tracking(1.0)
                    .foregroundStyle(BrandTheme.textSecondary)

                Spacer()

                Text(isAuthorized ? "IPHONE MONITOR + MANUAL" : "ACCESS REQUIRED FOR LIVE DATA")
                    .font(BrandTheme.telemetryFont(size: 10, weight: .bold))
                    .foregroundStyle(isAuthorized ? BrandTheme.workGreen : BrandTheme.alertRed)
            }

            // Mode Selector
            Picker("Data Source", selection: Binding(
                get: { store.preferences.activeDataSource },
                set: { store.setDataSource($0) }
            )) {
                ForEach(DataSourceProvenance.allCases) { source in
                    Text(source.badgeTitle).tag(source)
                }
            }
            .pickerStyle(.segmented)

            // Current Calculated Values
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Calculated Work")
                        .font(BrandTheme.captionFont(size: 11, weight: .medium))
                        .foregroundStyle(BrandTheme.textSecondary)
                    Text(store.permissionState == .denied && store.preferences.activeDataSource == .liveScreenTime ? "0m" : DurationFormatting.shortHoursMinutes(minutes: report.totalWorkMinutes))
                        .font(BrandTheme.roundedMetricFont(size: 18, weight: .bold))
                        .foregroundStyle(store.permissionState == .denied && store.preferences.activeDataSource == .liveScreenTime ? BrandTheme.textSecondary : BrandTheme.workGreen)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Divider().overlay(BrandTheme.divider).frame(height: 32)

                VStack(alignment: .leading, spacing: 3) {
                    Text("Calculated Relax")
                        .font(BrandTheme.captionFont(size: 11, weight: .medium))
                        .foregroundStyle(BrandTheme.textSecondary)
                    Text(store.permissionState == .denied && store.preferences.activeDataSource == .liveScreenTime ? "0m" : DurationFormatting.shortHoursMinutes(minutes: report.totalRelaxMinutes))
                        .font(BrandTheme.roundedMetricFont(size: 18, weight: .bold))
                        .foregroundStyle(store.permissionState == .denied && store.preferences.activeDataSource == .liveScreenTime ? BrandTheme.textSecondary : BrandTheme.alertRed)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Divider().overlay(BrandTheme.divider).frame(height: 32)

                VStack(alignment: .trailing, spacing: 3) {
                    Text("Today's Ratio")
                        .font(BrandTheme.captionFont(size: 11, weight: .medium))
                        .foregroundStyle(BrandTheme.textSecondary)
                    Text(store.permissionState == .denied && store.preferences.activeDataSource == .liveScreenTime ? "-- : 1" : report.ratioDisplay)
                        .font(BrandTheme.roundedMetricFont(size: 18, weight: .bold))
                        .foregroundStyle(BrandTheme.textPrimary)
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .padding(14)
            .background(BrandTheme.raisedSurface)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .padding(16)
        .background(BrandTheme.surfaceGraphite)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(BrandTheme.cardBorder, lineWidth: 0.8)
        )
    }

    // MARK: - Privacy Guarantees Card
    private var privacyGuaranteesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("PRIVACY & ARCHITECTURE")
                .font(BrandTheme.telemetryFont(size: 11, weight: .bold))
                .tracking(1.0)
                .foregroundStyle(BrandTheme.textSecondary)

            privacyRow(
                icon: "lock.shield.fill",
                title: "100% On-Device",
                detail: "All usage calculations execute inside Apple's local sandbox. No data is ever transmitted to remote servers."
            )

            privacyRow(
                icon: "eye.slash.fill",
                title: "No Content Access",
                detail: "Balance measures app usage durations only. It never reads personal messages, browsing history, or in-app content."
            )

            privacyRow(
                icon: "battery.100.bolt",
                title: "Battery Optimized",
                detail: "Screen Time data is collected by iOS at the system level with zero background CPU overhead."
            )
        }
        .padding(16)
        .background(BrandTheme.surfaceGraphite)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(BrandTheme.cardBorder, lineWidth: 0.8)
        )
    }

    private func privacyRow(icon: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(BrandTheme.accentBlue)
                .frame(width: 24, height: 24)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(BrandTheme.displayFont(size: 13, weight: .bold))
                    .foregroundStyle(BrandTheme.textPrimary)

                Text(detail)
                    .font(BrandTheme.captionFont(size: 12, weight: .regular))
                    .foregroundStyle(BrandTheme.textSecondary)
            }
        }
        .padding(.vertical, 4)
    }

    // MARK: - Helpers
    private var isAuthorized: Bool {
        store.permissionState == .authorized
    }

    private var statusColor: Color {
        switch store.permissionState {
        case .authorized: return BrandTheme.workGreen
        case .notDetermined: return BrandTheme.accentBlue
        case .denied, .restricted: return BrandTheme.alertRed
        case .simulatorOrEntitlementUnavailable: return BrandTheme.accentBlue
        }
    }

    private var statusText: String {
        switch store.permissionState {
        case .authorized: return "ALLOWED"
        case .denied, .restricted: return "DENIED"
        case .notDetermined, .simulatorOrEntitlementUnavailable: return "NOT DETERMINED"
        }
    }
}
