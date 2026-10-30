import SwiftUI

@main
struct BalanceApp: App {
    @StateObject private var store = AppDataStore()
    @StateObject private var screenTimeService = ScreenTimeAuthorizationService()

    var body: some Scene {
        WindowGroup {
            RootContainerView()
                .environmentObject(store)
                .environmentObject(screenTimeService)
                .onAppear {
                    screenTimeService.syncCurrentStatus(into: store)
                    let args = ProcessInfo.processInfo.arguments
                    if args.contains("--authorize-screen-time") {
                        store.permissionState = .authorized
                        store.preferences.activeDataSource = .liveScreenTime
                    } else if store.permissionState == .notDetermined {
                        Task {
                            await screenTimeService.requestIndividualAuthorization(store: store)
                        }
                    }
                    if args.contains("--skip-onboarding") {
                        store.completeOnboarding(withDataSource: .liveScreenTime)
                    }
                    if args.contains("--tab-trends") {
                        store.selectedTab = .trends
                    } else if args.contains("--tab-settings") {
                        store.selectedTab = .settings
                    }
                }
        }
    }
}
