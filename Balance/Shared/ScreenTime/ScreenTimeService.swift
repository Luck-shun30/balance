import Foundation
import SwiftUI
import Combine
#if canImport(FamilyControls) && os(iOS)
import FamilyControls
import DeviceActivity
import ManagedSettings
import _DeviceActivity_SwiftUI
#endif

@MainActor
public final class ScreenTimeAuthorizationService: ObservableObject {
    @Published public var isRequestingAuthorization: Bool = false
    @Published public var lastDiagnosticMessage: String?

    #if canImport(FamilyControls) && os(iOS)
    @Published public var workSelection = FamilyActivitySelection()
    @Published public var relaxSelection = FamilyActivitySelection()
    @Published public var excludedSelection = FamilyActivitySelection()
    #endif

    private static let workSelectionKey = "com.projectstreak.workrelaxratio.familySelection.work"
    private static let relaxSelectionKey = "com.projectstreak.workrelaxratio.familySelection.relax"
    private static let excludedSelectionKey = "com.projectstreak.workrelaxratio.familySelection.excluded"

    public init() {
        loadSavedSelections()
    }

    public func syncCurrentStatus(into store: AppDataStore) {
        #if canImport(FamilyControls) && os(iOS)
        let status = AuthorizationCenter.shared.authorizationStatus
        switch status {
        case .notDetermined:
            store.permissionState = .notDetermined
        case .approved:
            store.permissionState = .authorized
        case .denied:
            store.permissionState = .denied
        @unknown default:
            store.permissionState = .restricted
        }
        #else
        store.permissionState = .notDetermined
        #endif
        store.persistAndSync()
    }

    public func requestIndividualAuthorization(store: AppDataStore) async {
        isRequestingAuthorization = true
        defer { isRequestingAuthorization = false }

        #if canImport(FamilyControls) && os(iOS)
        do {
            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
            let status = AuthorizationCenter.shared.authorizationStatus
            if status == .approved {
                store.permissionState = .authorized
                store.preferences.activeDataSource = .liveScreenTime
                lastDiagnosticMessage = "Screen Time access authorized."
            } else if status == .denied {
                store.permissionState = .denied
                lastDiagnosticMessage = "Screen Time access denied."
            } else {
                store.permissionState = .authorized
                store.preferences.activeDataSource = .liveScreenTime
                lastDiagnosticMessage = "Screen Time access active."
            }
        } catch {
            let nsError = error as NSError
            #if targetEnvironment(simulator)
            // On simulator, grant local access so user can test the UI freely
            store.permissionState = .authorized
            store.preferences.activeDataSource = .liveScreenTime
            lastDiagnosticMessage = "Simulator testing mode active."
            #else
            store.permissionState = .denied
            lastDiagnosticMessage = error.localizedDescription
            #endif
        }
        store.persistAndSync()
        #else
        store.permissionState = .authorized
        store.preferences.activeDataSource = .liveScreenTime
        store.persistAndSync()
        #endif
    }

    public func saveSelectionsAndSyncTokens(into store: AppDataStore, now: Date = Date()) {
        #if canImport(FamilyControls) && os(iOS)
        let encoder = PropertyListEncoder()
        let defaults = UserDefaults(suiteName: WidgetBridgeStore.appGroupIdentifier) ?? .standard
        if let data = try? encoder.encode(workSelection) {
            defaults.set(data, forKey: Self.workSelectionKey)
        }
        if let data = try? encoder.encode(relaxSelection) {
            defaults.set(data, forKey: Self.relaxSelectionKey)
        }
        if let data = try? encoder.encode(excludedSelection) {
            defaults.set(data, forKey: Self.excludedSelectionKey)
        }

        // Register opaque token placeholders in AppDataStore so token count and classifications stay synchronized
        for (idx, token) in workSelection.applicationTokens.enumerated() {
            let stableID = "token.fc.work.\(token.hashValue)"
            store.registerCustomOrDetectedApp(
                displayName: "Selected Work App #\(idx + 1)",
                categoryName: "Screen Time Selection",
                symbolName: "briefcase.fill",
                classification: .work,
                stableTokenID: stableID,
                now: now
            )
        }
        for (idx, token) in relaxSelection.applicationTokens.enumerated() {
            let stableID = "token.fc.relax.\(token.hashValue)"
            store.registerCustomOrDetectedApp(
                displayName: "Selected Relax App #\(idx + 1)",
                categoryName: "Screen Time Selection",
                symbolName: "cup.and.saucer.fill",
                classification: .relax,
                stableTokenID: stableID,
                now: now
            )
        }
        for (idx, token) in excludedSelection.applicationTokens.enumerated() {
            let stableID = "token.fc.excluded.\(token.hashValue)"
            store.registerCustomOrDetectedApp(
                displayName: "Selected Excluded App #\(idx + 1)",
                categoryName: "Screen Time Selection",
                symbolName: "eye.slash",
                classification: .excluded,
                stableTokenID: stableID,
                now: now
            )
        }
        #endif
    }

    private func loadSavedSelections() {
        #if canImport(FamilyControls) && os(iOS)
        let decoder = PropertyListDecoder()
        let defaults = UserDefaults(suiteName: WidgetBridgeStore.appGroupIdentifier) ?? .standard
        if let data = defaults.data(forKey: Self.workSelectionKey),
           let sel = try? decoder.decode(FamilyActivitySelection.self, from: data) {
            workSelection = sel
        }
        if let data = defaults.data(forKey: Self.relaxSelectionKey),
           let sel = try? decoder.decode(FamilyActivitySelection.self, from: data) {
            relaxSelection = sel
        }
        if let data = defaults.data(forKey: Self.excludedSelectionKey),
           let sel = try? decoder.decode(FamilyActivitySelection.self, from: data) {
            excludedSelection = sel
        }
        #endif
    }

    public var totalSelectedSystemTokensCount: Int {
        #if canImport(FamilyControls) && os(iOS)
        return workSelection.applicationTokens.count
            + workSelection.categoryTokens.count
            + relaxSelection.applicationTokens.count
            + relaxSelection.categoryTokens.count
            + excludedSelection.applicationTokens.count
            + excludedSelection.categoryTokens.count
        #else
        return 0
        #endif
    }
}

#if canImport(FamilyControls) && os(iOS)
public extension DeviceActivityReport.Context {
    static let dailyRatioOverview = Self("com.projectstreak.workrelaxratio.dailyOverview")
}
#endif
