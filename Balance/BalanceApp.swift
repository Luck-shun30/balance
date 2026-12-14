import SwiftUI

@main
struct BalanceApp: App {
    @StateObject private var store = AppDataStore()
    @StateObject private var screenTimeService = ScreenTimeAuthorizationService()
    @Environment(\.scenePhase) private var scenePhase

    public init() {
        FontRegistration.registerFontsIfNeeded()
    }

    var body: some Scene {
        WindowGroup {
            RootContainerView()
                .environmentObject(store)
                .environmentObject(screenTimeService)
                .onAppear {
                    let args = ProcessInfo.processInfo.arguments
                    if args.contains("--authorize-screen-time") {
                        store.permissionState = .authorized
                        store.preferences.activeDataSource = .liveScreenTime
                    }
                    if args.contains("--skip-onboarding") && !args.contains("--sample-mode") && !args.contains("--manual-mode") {
                        store.completeOnboarding(withDataSource: .liveScreenTime)
                    } else if args.contains("--skip-onboarding") {
                        store.completeOnboarding()
                    }
                    if args.contains("--tab-trends") {
                        store.selectedTab = .trends
                    } else if args.contains("--tab-settings") {
                        store.selectedTab = .settings
                    }

                    // Defer initial sync work by one run-loop turn so first-launch onboarding renders at 120Hz immediately.
                    Task { @MainActor in
                        await Task.yield()
                        store.applySharedWorkSplits()
                        if !args.contains("--simulate-multidevice") {
                            screenTimeService.syncCurrentStatus(into: store)
                            if screenTimeService.totalSelectedSystemTokensCount > 0 {
                                screenTimeService.saveSelectionsAndSyncTokens(into: store)
                            }
                            screenTimeService.syncMonitorEvents(into: store)
                        }
                        store.syncWidgetSnapshot()

                        if store.preferences.hasCompletedOnboarding &&
                            store.permissionState == .notDetermined &&
                            !args.contains("--authorize-screen-time") {
                            await screenTimeService.requestIndividualAuthorization(store: store)
                        }
                    }
                }
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase == .active {
                        store.applySharedWorkSplits()
                        if !ProcessInfo.processInfo.arguments.contains("--simulate-multidevice") {
                            screenTimeService.syncCurrentStatus(into: store)
                            screenTimeService.syncMonitorEvents(into: store)
                        }
                        store.syncWidgetSnapshot()
                    }
                }
        }
    }
}
