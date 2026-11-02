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
    @Namespace private var tabNamespace

    private var mainThreeTabShell: some View {
        currentTabContent
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                liquidGlassFullWidthTabBar
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    .padding(.bottom, 6)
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

    private var liquidGlassFullWidthTabBar: some View {
        HStack(spacing: 0) {
            ForEach(AppDataStore.AppTab.allCases) { tab in
                let isSelected = (store.selectedTab == tab)
                Button {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
                        store.selectedTab = tab
                    }
                    store.triggerHaptic(.selection)
                } label: {
                    ZStack {
                        // Active Tab Pill Backing (matching user reference screenshot)
                        if isSelected {
                            Capsule()
                                .fill(colorScheme == .dark ? Color.black.opacity(0.40) : Color.black.opacity(0.08))
                                .overlay(
                                    Capsule()
                                        .strokeBorder(
                                            LinearGradient(
                                                colors: [
                                                    Color.white.opacity(colorScheme == .dark ? 0.30 : 0.55),
                                                    Color.white.opacity(0.08),
                                                    Color.clear
                                                ],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            ),
                                            lineWidth: 1.0
                                        )
                                )
                                .padding(.horizontal, 4)
                                .padding(.vertical, 3)
                                .matchedGeometryEffect(id: "activeTabCapsule", in: tabNamespace)
                        }

                        // Tab Item Contents: Icon on Top, Label Below (matching user reference screenshot)
                        VStack(spacing: 3) {
                            if isSelected {
                                ZStack {
                                    Circle()
                                        .fill(BrandTheme.workGreen)
                                        .frame(width: 32, height: 32)
                                    Image(systemName: tab.symbolName)
                                        .font(.system(size: 15, weight: .bold))
                                        .foregroundStyle(Color.black)
                                }
                                .frame(height: 32)

                                Text(tab.title)
                                    .font(BrandTheme.displayFont(size: 11, weight: .bold))
                                    .foregroundStyle(BrandTheme.workGreen)
                            } else {
                                ZStack {
                                    Image(systemName: tab.symbolName)
                                        .font(.system(size: 20, weight: .semibold))
                                        .foregroundStyle(colorScheme == .dark ? Color.white : Color(red: 22.0 / 255.0, green: 22.0 / 255.0, blue: 26.0 / 255.0))
                                }
                                .frame(height: 32)

                                Text(tab.title)
                                    .font(BrandTheme.displayFont(size: 11, weight: .semibold))
                                    .foregroundStyle(colorScheme == .dark ? Color.white.opacity(0.85) : Color(red: 65.0 / 255.0, green: 65.0 / 255.0, blue: 72.0 / 255.0))
                            }
                        }
                        .padding(.vertical, 6)
                        .frame(maxWidth: .infinity)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(tab.title) Tab")
                .accessibilityAddTraits(isSelected ? [.isSelected] : [])
            }
        }
        .padding(5)
        .frame(height: 66)
        .frame(maxWidth: .infinity)
        .background {
            // Apple Native Liquid Glass Material
            Capsule()
                .fill(.ultraThinMaterial)
        }
        .overlay {
            // Specular top-edge gradient glow + fine rim
            ZStack {
                Capsule()
                    .strokeBorder(
                        LinearGradient(
                            stops: [
                                .init(color: Color.white.opacity(colorScheme == .dark ? 0.65 : 0.85), location: 0.0),
                                .init(color: Color.white.opacity(colorScheme == .dark ? 0.22 : 0.35), location: 0.35),
                                .init(color: Color.white.opacity(0.04), location: 0.7),
                                .init(color: Color.clear, location: 1.0)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 1.2
                    )

                Capsule()
                    .strokeBorder(
                        colorScheme == .dark ? Color.white.opacity(0.14) : Color.black.opacity(0.10),
                        lineWidth: 0.8
                    )
            }
        }
        .shadow(
            color: Color.black.opacity(colorScheme == .dark ? 0.45 : 0.14),
            radius: 20,
            x: 0,
            y: 8
        )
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
