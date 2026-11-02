import SwiftUI

public struct RootContainerView: View {
    @EnvironmentObject private var store: AppDataStore
    @EnvironmentObject private var screenTimeService: ScreenTimeAuthorizationService

    @State private var showAppClassificationSheet = false
    @State private var showGoalsSheet = false
    @State private var showManualAdjustmentsSheet = false
    @State private var showPermissionsInfoSheet = false
    @State private var showWidgetsSheet = false

    public init() {}

    public var body: some View {
        Group {
            if !store.preferences.hasCompletedOnboarding {
                OnboardingFlowView()
            } else {
                mainThreeTabShell
            }
        }
        .preferredColorScheme({
            switch store.preferences.appearance {
            case .light: return .light
            case .dark: return .dark
            case .system: return nil
            }
        }())
        .onOpenURL { url in
            if url.host == "widgets" {
                showWidgetsSheet = true
            } else if url.host == "apps" {
                showAppClassificationSheet = true
            } else if url.host == "goals" {
                showGoalsSheet = true
            } else if url.host == "adjustments" {
                showManualAdjustmentsSheet = true
            } else {
                store.handleDeepLink(url)
            }
        }
        .onAppear {
            let args = ProcessInfo.processInfo.arguments
            if args.contains("--tab-trends") {
                store.selectedTab = .trends
            } else if args.contains("--tab-settings") {
                store.selectedTab = .settings
            } else if args.contains("--tab-overview") {
                store.selectedTab = .overview
            }
            if args.contains("--theme-light") {
                store.preferences.appearance = .light
            } else if args.contains("--theme-dark") {
                store.preferences.appearance = .dark
            }
            if args.contains("--open-apps-sheet") {
                showAppClassificationSheet = true
            } else if args.contains("--open-goals-sheet") {
                showGoalsSheet = true
            } else if args.contains("--open-adjustments-sheet") {
                showManualAdjustmentsSheet = true
            } else if args.contains("--open-widgets-sheet") {
                showWidgetsSheet = true
            }
        }
        .sheet(isPresented: $showAppClassificationSheet) {
            AppClassificationSheet()
                .environmentObject(store)
                .environmentObject(screenTimeService)
        }
        .sheet(isPresented: $showGoalsSheet) {
            GoalsManagementSheet()
                .environmentObject(store)
        }
        .sheet(isPresented: $showManualAdjustmentsSheet) {
            ManualAdjustmentsSheet()
                .environmentObject(store)
        }
        .sheet(isPresented: $showPermissionsInfoSheet) {
            permissionsExplainerSheet
        }
        .sheet(isPresented: $showWidgetsSheet) {
            WidgetPreviewSheet()
                .environmentObject(store)
        }
    }

    @Environment(\.colorScheme) private var colorScheme

    private var mainThreeTabShell: some View {
        currentTabContent
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                dockedLiquidGlassNavBar
            }
            .background(BrandTheme.canvasMidnight.ignoresSafeArea())
    }

    @ViewBuilder
    private var currentTabContent: some View {
        switch store.selectedTab {
        case .overview:
            OverviewScreen(
                onOpenAppClassification: { showAppClassificationSheet = true },
                onOpenGoals: { showGoalsSheet = true },
                onOpenManualAdjustments: { showManualAdjustmentsSheet = true },
                onOpenPermissionsInfo: { showPermissionsInfoSheet = true }
            )
        case .trends:
            TrendsAnalyticsScreen(
                onOpenAppClassification: { showAppClassificationSheet = true },
                onOpenGoals: { showGoalsSheet = true },
                onOpenManualAdjustments: { showManualAdjustmentsSheet = true },
                onOpenPermissionsInfo: { showPermissionsInfoSheet = true }
            )
        case .settings:
            SettingsScreen(
                onOpenAppClassification: { showAppClassificationSheet = true },
                onOpenGoals: { showGoalsSheet = true },
                onOpenManualAdjustments: { showManualAdjustmentsSheet = true }
            )
        }
    }

    private var activeTabPillBg: Color {
        colorScheme == .dark
            ? Color(red: 45.0 / 255.0, green: 45.0 / 255.0, blue: 52.0 / 255.0)
            : Color.black
    }

    private var dockedLiquidGlassNavBar: some View {
        VStack(spacing: 0) {
            // Inner Liquid Glass Capsule Dock (matching image copy 2.png + Xcode SwiftUI liquid glass)
            HStack(spacing: 8) {
                ForEach(AppDataStore.AppTab.allCases) { tab in
                    let isSelected = (store.selectedTab == tab)
                    Button {
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
                            store.selectedTab = tab
                        }
                        store.triggerHaptic(.selection)
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: tab.symbolName)
                                .font(.system(size: 16, weight: isSelected ? .bold : .semibold))
                            if isSelected {
                                Text(tab.title)
                                    .font(BrandTheme.displayFont(size: 14, weight: .bold))
                                    .transition(.scale(scale: 0.9).combined(with: .opacity))
                            }
                        }
                        .foregroundStyle(isSelected ? Color.white : BrandTheme.textPrimary)
                        .padding(.horizontal, isSelected ? 18 : 14)
                        .padding(.vertical, 10)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(activeTabPillBg)
                                    .overlay(
                                        Capsule()
                                            .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.35 : 0.2), lineWidth: 0.8)
                                    )
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(tab.title) Tab")
                    .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                }
            }
            .padding(6)
            .selectiveGlass(in: Capsule())
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 6)
        }
        .frame(maxWidth: .infinity)
        .background {
            // Docked glass shelf spanning through safe area at the bottom
            Rectangle()
                .fill(.ultraThinMaterial)
                .ignoresSafeArea(edges: .bottom)
                .overlay(alignment: .top) {
                    Divider()
                        .opacity(colorScheme == .dark ? 0.25 : 0.15)
                }
        }
    }

    private var permissionsExplainerSheet: some View {
        NavigationStack {
            ZStack {
                BrandTheme.canvasMidnight.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: BrandTheme.spacingLG) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Screen Time Capability & Limitations")
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(BrandTheme.textPrimary)
                            Text("Status: \(store.permissionState.displayTitle)")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(BrandTheme.workGreen)
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            Text("1. Entitlement Requirement")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(BrandTheme.textPrimary)
                            Text("Apple's FamilyControls and DeviceActivity frameworks require the com.apple.developer.family-controls entitlement provisioned by a paid Apple Developer account (and Apple distribution approval for TestFlight/App Store).")
                                .font(.caption)
                                .foregroundStyle(BrandTheme.textSecondary)

                            Divider().overlay(BrandTheme.divider)

                            Text("2. iOS Simulator Limitation")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(BrandTheme.textPrimary)
                            Text("In iOS Simulator, the system FamilyControlsAgent daemon is inactive and cannot grant authorization or emit live telemetry. Work / Relax Ratio detects this transparently and lets you switch between clearly labeled Sample Data and Personal Manual Mode.")
                                .font(.caption)
                                .foregroundStyle(BrandTheme.textSecondary)

                            Divider().overlay(BrandTheme.divider)

                            Text("3. Report Extension Privacy Sandbox")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(BrandTheme.textPrimary)
                            Text("DeviceActivityReportExtension runs in a strict system sandbox with no network access. All calculations and classifications stay on your device.")
                                .font(.caption)
                                .foregroundStyle(BrandTheme.textSecondary)
                        }
                        .graphiteCard()
                    }
                    .padding(BrandTheme.screenGutter)
                }
            }
            .navigationTitle("Screen Time Architecture")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        showPermissionsInfoSheet = false
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
