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
                    let args = ProcessInfo.processInfo.arguments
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
