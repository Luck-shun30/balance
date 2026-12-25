import SwiftUI

public struct RootContainerView: View {
    @EnvironmentObject private var store: AppDataStore
    @EnvironmentObject private var screenTimeService: ScreenTimeAuthorizationService

    @State private var activeSheet: AppSheetRoute?

    /// One route enum keeps every presented sheet in a single, reliable place.
    private enum AppSheetRoute: String, Identifiable {
        case apps
        case goals
        case manualAdjustments
        case permissions
        case widgets

        var id: String { rawValue }
    }

    public init() {}

    public var body: some View {
        Group {
            if !store.preferences.hasCompletedOnboarding {
                OnboardingFlowView()
            } else {
                nativeLiquidGlassTabShell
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
                activeSheet = .widgets
            } else if url.host == "apps" {
                activeSheet = .apps
            } else if url.host == "goals" {
                activeSheet = .goals
            } else if url.host == "adjustments" {
                activeSheet = .manualAdjustments
            } else {
                store.handleDeepLink(url)
            }
        }
        .onAppear {
            ReportHapticBridge.startHostListener { kind in
                guard store.preferences.hapticsEnabled else { return }
                switch kind {
                case .grab:
                    HapticManager.prepareDial()
                    HapticManager.mediumImpact()
                case .detent:
                    HapticManager.rigidTick()
                case .release:
                    HapticManager.lightTick()
                }
            }
            let args = ProcessInfo.processInfo.arguments
            if args.contains("--tab-trends") {
                store.selectedTab = .trends
            } else if args.contains("--tab-settings") {
                store.selectedTab = .settings
            } else if args.contains("--tab-goals") {
                store.selectedTab = .goals
            } else if args.contains("--tab-overview") {
                store.selectedTab = .overview
            }
            if args.contains("--theme-light") {
                store.preferences.appearance = .light
            } else if args.contains("--theme-dark") {
                store.preferences.appearance = .dark
            }
            if args.contains("--open-apps-sheet") {
                activeSheet = .apps
            } else if args.contains("--open-goals-sheet") {
                activeSheet = .goals
            } else if args.contains("--open-adjustments-sheet") {
                activeSheet = .manualAdjustments
            } else if args.contains("--open-widgets-sheet") {
                activeSheet = .widgets
            }
        }
        .sheet(item: $activeSheet) { route in
            switch route {
            case .apps:
                AppClassificationSheet()
                    .environmentObject(store)
                    .environmentObject(screenTimeService)
            case .goals:
                NavigationStack {
                    GoalsManagementSheet(isModal: true)
                        .environmentObject(store)
                }
            case .manualAdjustments:
                ManualAdjustmentsSheet()
                    .environmentObject(store)
            case .permissions:
                ScreenTimeSetupView()
                    .environmentObject(store)
                    .environmentObject(screenTimeService)
            case .widgets:
                WidgetPreviewSheet()
                    .environmentObject(store)
            }
        }
    }

    // MARK: - Native iOS 26 SwiftUI TabView & Tab API Shell
    private var nativeLiquidGlassTabShell: some View {
        TabView(selection: $store.selectedTab) {
            Tab("Overview", systemImage: "square.grid.2x2.fill", value: .overview) {
                NavigationStack {
                    OverviewScreen(
                        onOpenAppClassification: { activeSheet = .apps },
                        onOpenGoals: { activeSheet = .goals },
                        onOpenManualAdjustments: { activeSheet = .manualAdjustments },
                        onOpenPermissionsInfo: { activeSheet = .permissions }
                    )
                }
            }

            Tab("Trends", systemImage: "list.bullet.rectangle.portrait.fill", value: .trends) {
                NavigationStack {
                    TrendsAnalyticsScreen(
                        onOpenAppClassification: { activeSheet = .apps },
                        onOpenGoals: { activeSheet = .goals },
                        onOpenManualAdjustments: { activeSheet = .manualAdjustments },
                        onOpenPermissionsInfo: { activeSheet = .permissions }
                    )
                }
            }

            Tab("Goals", systemImage: "target", value: .goals) {
                NavigationStack {
                    GoalsManagementSheet(isModal: false)
                }
            }

            Tab("Settings", systemImage: "gearshape.fill", value: .settings) {
                NavigationStack {
                    SettingsScreen(
                        onOpenAppClassification: { activeSheet = .apps },
                        onOpenGoals: { activeSheet = .goals },
                        onOpenManualAdjustments: { activeSheet = .manualAdjustments }
                    )
                }
            }

            Tab("Log", systemImage: "plus", value: .log, role: .search) {
                Color.clear
            }
        }
        .tint(BrandTheme.accentBlue)
        .toolbarBackground(.visible, for: .tabBar)
        .toolbarBackground(BrandTheme.canvasMidnight, for: .tabBar)
        .onChange(of: store.selectedTab) { oldTab, newTab in
            if newTab == .log {
                openLogSession(from: oldTab)
            } else if oldTab == .overview || oldTab == .trends {
                // Leaving Overview or Trends: close any report sheet for good.
                ReportSheetSignal.requestDismiss()
            }
        }
    }

    private func openLogSession(from oldTab: AppDataStore.AppTab) {
        HapticManager.mediumImpact()
        let returnTab: AppDataStore.AppTab = (oldTab == .log) ? .overview : oldTab
        if returnTab == .overview || returnTab == .trends {
            // Close any open report sheet first so two sheets never stack.
            ReportSheetSignal.requestDismiss()
            DispatchQueue.main.async {
                store.selectedTab = returnTab
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + ReportSheetSignal.logSessionDelay) {
                if store.selectedTab == returnTab {
                    activeSheet = .manualAdjustments
                }
            }
        } else {
            activeSheet = .manualAdjustments
            DispatchQueue.main.async {
                store.selectedTab = returnTab
            }
        }
    }
}

