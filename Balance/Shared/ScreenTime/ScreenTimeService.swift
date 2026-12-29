import Foundation
import SwiftUI
import Combine
import CryptoKit
#if canImport(UIKit)
import UIKit
#endif
#if canImport(FamilyControls) && os(iOS)
import FamilyControls
import DeviceActivity
import ManagedSettings
import _DeviceActivity_SwiftUI
#endif

@MainActor
public final class ScreenTimeAuthorizationService: ObservableObject {
    @Published public var isRequestingAuthorization: Bool = false
    @Published public var isMonitoringActive: Bool = false
    @Published public var systemAuthorizationApproved: Bool = false
    @Published public private(set) var lastRequestFailure: ScreenTimeRequestFailure?
    @Published public var lastDiagnosticMessage: String?

    #if canImport(FamilyControls) && os(iOS)
    @Published public var workSelection = FamilyActivitySelection()
    @Published public var relaxSelection = FamilyActivitySelection()
    @Published public var excludedSelection = FamilyActivitySelection()
    @Published public var appTokensByStableID: [String: ApplicationToken] = [:]
    @Published public var categoryTokensByStableID: [String: ActivityCategoryToken] = [:]
    @Published public var webDomainTokensByStableID: [String: WebDomainToken] = [:]
    #endif

    private static var workSelectionKey: String { ScreenTimeSharedConstants.workSelectionKey }
    private static var relaxSelectionKey: String { ScreenTimeSharedConstants.relaxSelectionKey }
    private static var excludedSelectionKey: String { ScreenTimeSharedConstants.excludedSelectionKey }

    private let authorizer: any ScreenTimeAuthorizing
    private var statusObservation: AnyCancellable?

    /// Launch arguments that simulate access for UI checks; the iOS status must not overwrite them.
    private static var usesSimulatedAccess: Bool {
        let args = ProcessInfo.processInfo.arguments
        return args.contains("--simulate-multidevice") || args.contains("--authorize-screen-time")
    }

    public init(authorizer: (any ScreenTimeAuthorizing)? = nil) {
        let authorizer = authorizer ?? SystemScreenTimeAuthorizer()
        self.authorizer = authorizer
        self.systemAuthorizationApproved = (authorizer.currentStatus == .approved)
        loadSavedSelections()
    }

    /// Keeps the store in step with iOS, which can report the real status only after launch.
    public func startObservingSystemStatus(into store: AppDataStore) {
        guard statusObservation == nil else { return }
        statusObservation = authorizer.statusChanges.sink { [weak self, weak store] in
            MainActor.assumeIsolated {
                guard let self, let store else { return }
                self.syncCurrentStatus(into: store)
            }
        }
    }

    /// Combines what iOS reports now with the last outcome saved by the app.
    /// Only iOS can make the state `.authorized`; a saved value never can.
    static func reconciledState(
        system: ScreenTimeSystemStatus,
        saved: ScreenTimePermissionState
    ) -> ScreenTimePermissionState {
        switch system {
        case .approved:
            return .authorized
        case .denied:
            // Keep a more specific reason from the last request.
            return saved == .restricted || saved == .simulatorOrEntitlementUnavailable ? saved : .denied
        case .notDetermined:
            // iOS can report "not determined" even after a refusal, so keep a saved refusal or failure.
            return saved == .authorized ? .notDetermined : saved
        }
    }

    public func syncCurrentStatus(into store: AppDataStore) {
        guard !Self.usesSimulatedAccess else { return }
        let status = authorizer.currentStatus
        systemAuthorizationApproved = (status == .approved)
        if status == .approved {
            applyApproval(into: store)
        } else {
            store.permissionState = Self.reconciledState(system: status, saved: store.permissionState)
        }
        loadSavedSelections()
        store.persistAndSync()
    }

    /// Asks iOS for access. The system prompt is the only place a person allows or declines.
    public func requestIndividualAuthorization(store: AppDataStore) async {
        guard !isRequestingAuthorization else { return }
        isRequestingAuthorization = true
        defer { isRequestingAuthorization = false }

        do {
            try await authorizer.requestAuthorization()
            switch authorizer.currentStatus {
            case .approved:
                systemAuthorizationApproved = true
                applyApproval(into: store)
                store.preferences.activeDataSource = .liveScreenTime
            case .denied:
                recordFailure(.declined, into: store)
            case .notDetermined:
                recordFailure(.notConfirmed, into: store)
            }
        } catch {
            recordFailure((error as? ScreenTimeRequestFailure) ?? .unavailable, into: store)
        }
        store.persistAndSync()
    }

    /// The most specific explanation available for a state without access.
    public func accessMessage(for state: ScreenTimePermissionState) -> String {
        if let failure = lastRequestFailure, failure.permissionState == state {
            return failure.userMessage
        }
        return state.userGuidance
    }

    private func applyApproval(into store: AppDataStore) {
        lastRequestFailure = nil
        let previous = store.permissionState
        guard previous != .authorized else { return }
        store.permissionState = .authorized
        // Without access, onboarding falls back to the manual log, so new access brings live data
        // back. Coming from "not determined" is not new: iOS can report that briefly at launch,
        // and the person may have picked the manual log themselves.
        if previous != .notDetermined && store.preferences.activeDataSource == .manualOnly {
            store.preferences.activeDataSource = .liveScreenTime
        }
        if totalSelectedSystemTokensCount > 0, startDailyMonitoring() {
            store.clearTodayMonitorBuckets()
        }
    }

    private func recordFailure(_ failure: ScreenTimeRequestFailure, into store: AppDataStore) {
        systemAuthorizationApproved = false
        lastRequestFailure = failure
        store.permissionState = failure.permissionState
    }

    #if canImport(FamilyControls) && os(iOS)
    private func deterministicID<T: Encodable>(for token: T, kind: String) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        if let data = try? encoder.encode(token) {
            let hash = SHA256.hash(data: data)
            let hex = hash.prefix(8).map { String(format: "%02x", $0) }.joined()
            return "token.fc.\(kind).\(hex)"
        }
        return "token.fc.\(kind).\(UUID().uuidString.prefix(8).lowercased())"
    }
    #endif

    private var storageDefaults: UserDefaults {
        if FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: WidgetBridgeStore.appGroupIdentifier) != nil,
           let groupDefaults = UserDefaults(suiteName: WidgetBridgeStore.appGroupIdentifier) {
            return groupDefaults
        }
        return .standard
    }

    public func saveSelectionsAndSyncTokens(into store: AppDataStore, now: Date = Date()) {
        #if canImport(FamilyControls) && os(iOS)
        let encoder = PropertyListEncoder()
        let decoder = PropertyListDecoder()
        let defaults = storageDefaults

        let previousWork = defaults.data(forKey: Self.workSelectionKey)
            .flatMap { try? decoder.decode(FamilyActivitySelection.self, from: $0) }
        let previousRelax = defaults.data(forKey: Self.relaxSelectionKey)
            .flatMap { try? decoder.decode(FamilyActivitySelection.self, from: $0) }
        let workChanged = previousWork.map {
            $0.applicationTokens != workSelection.applicationTokens ||
            $0.categoryTokens != workSelection.categoryTokens ||
            $0.webDomainTokens != workSelection.webDomainTokens
        } ?? false
        let relaxChanged = previousRelax.map {
            $0.applicationTokens != relaxSelection.applicationTokens ||
            $0.categoryTokens != relaxSelection.categoryTokens ||
            $0.webDomainTokens != relaxSelection.webDomainTokens
        } ?? false
        let didSelectionChange = workChanged || relaxChanged

        if let newWorkData = try? encoder.encode(workSelection) {
            defaults.set(newWorkData, forKey: Self.workSelectionKey)
        }
        if let newRelaxData = try? encoder.encode(relaxSelection) {
            defaults.set(newRelaxData, forKey: Self.relaxSelectionKey)
        }
        if let data = try? encoder.encode(excludedSelection) {
            defaults.set(data, forKey: Self.excludedSelectionKey)
        }

        appTokensByStableID.removeAll()
        categoryTokensByStableID.removeAll()
        webDomainTokensByStableID.removeAll()

        var collected: [AppClassification] = []

        func registerSelection(_ sel: FamilyActivitySelection, classification: AppCategoryClass, defaultSymbol: String) {
            for (idx, token) in sel.applicationTokens.enumerated() {
                let id = deterministicID(for: token, kind: "app")
                appTokensByStableID[id] = token
                collected.append(AppClassification(
                    stableTokenID: id,
                    classification: classification,
                    editedAt: now,
                    displayName: "\(classification.displayName) App \(idx + 1)",
                    categoryName: "Screen Time App",
                    symbolName: defaultSymbol,
                    isSystemToken: true,
                    deviceName: "iPhone",
                    deviceIcon: "iphone"
                ))
            }
            for (idx, token) in sel.categoryTokens.enumerated() {
                let id = deterministicID(for: token, kind: "cat")
                categoryTokensByStableID[id] = token
                collected.append(AppClassification(
                    stableTokenID: id,
                    classification: classification,
                    editedAt: now,
                    displayName: "\(classification.displayName) Category \(idx + 1)",
                    categoryName: "Screen Time Category",
                    symbolName: "square.grid.2x2.fill",
                    isSystemToken: true,
                    deviceName: "Category",
                    deviceIcon: "square.grid.2x2"
                ))
            }
            for (idx, token) in sel.webDomainTokens.enumerated() {
                let id = deterministicID(for: token, kind: "web")
                webDomainTokensByStableID[id] = token
                collected.append(AppClassification(
                    stableTokenID: id,
                    classification: classification,
                    editedAt: now,
                    displayName: "\(classification.displayName) Website \(idx + 1)",
                    categoryName: "Screen Time Website",
                    symbolName: "globe",
                    isSystemToken: true,
                    deviceName: "Web",
                    deviceIcon: "globe"
                ))
            }
        }

        registerSelection(workSelection, classification: .work, defaultSymbol: "briefcase.fill")
        registerSelection(relaxSelection, classification: .relax, defaultSymbol: "cup.and.saucer.fill")
        registerSelection(excludedSelection, classification: .excluded, defaultSymbol: "eye.slash")

        store.replaceSystemTokenClassifications(
            with: collected,
            clearSamplePlaceholders: store.preferences.activeDataSource == .liveScreenTime,
            now: now
        )
        if didSelectionChange {
            ScreenTimeMonitorBridge.resetTodayLog(at: now, calendar: store.activeCalendar)
            store.clearTodayMonitorBuckets(now: now)
        }
        if systemAuthorizationApproved {
            if startDailyMonitoring(forceRestart: didSelectionChange) {
                store.clearTodayMonitorBuckets(now: now)
            }
        }
        #endif
    }

    /// Forgets the chosen apps and stops counting them. Part of Reset Local Data.
    public func clearSelections() {
        #if canImport(FamilyControls) && os(iOS)
        DeviceActivityCenter().stopMonitoring()
        workSelection = FamilyActivitySelection()
        relaxSelection = FamilyActivitySelection()
        excludedSelection = FamilyActivitySelection()
        appTokensByStableID.removeAll()
        categoryTokensByStableID.removeAll()
        webDomainTokensByStableID.removeAll()
        #endif
        for defaults in [storageDefaults, .standard] {
            for key in [
                Self.workSelectionKey, Self.relaxSelectionKey, Self.excludedSelectionKey,
                ScreenTimeSharedConstants.monitoringSchemeSignatureKey,
                ScreenTimeSharedConstants.monitoringMembershipSignatureKey
            ] {
                defaults.removeObject(forKey: key)
            }
        }
        isMonitoringActive = false
        lastDiagnosticMessage = nil
    }

    public func syncMonitorEvents(
        into store: AppDataStore,
        containerURL: URL? = nil,
        now: Date = Date()
    ) {
        let resolvedURL = containerURL ?? ScreenTimeMonitorBridge.defaultContainerDirectoryURL
        let multiSnapshots = MultiDeviceReportBridge.loadAllSnapshots(from: resolvedURL)
        if !multiSnapshots.isEmpty {
            store.ingestMultiDeviceSnapshots(multiSnapshots, now: now)
        } else if let log = ScreenTimeMonitorBridge.loadLog(from: resolvedURL) {
            store.ingestMonitorLog(log, now: now)
        }
    }

    /// Returns true when the set of counted apps changed and today's monitor log
    /// was reset, so the caller should drop today's monitor buckets.
    @discardableResult
    public func startDailyMonitoring(forceRestart: Bool = false) -> Bool {
        #if canImport(FamilyControls) && os(iOS)
        let center = DeviceActivityCenter()
        let schedule = DeviceActivitySchedule(
            intervalStart: DateComponents(hour: 0, minute: 0),
            intervalEnd: DateComponents(hour: 23, minute: 59),
            repeats: true
        )

        let tiers = ScreenTimeSharedConstants.monitoringMilestoneTiers
        let (plan, rawPlan) = monitorPlans()
        let hasWork = !plan.work.isEmpty
        let hasRelax = !plan.relax.isEmpty

        let workActivityNames = ScreenTimeSharedConstants.workDailyActivityNames.map { DeviceActivityName($0) }
        let relaxActivityNames = ScreenTimeSharedConstants.relaxDailyActivityNames.map { DeviceActivityName($0) }
        let splitActivityNames = ScreenTimeSharedConstants.splitDailyActivityNames.map { $0.map { DeviceActivityName($0) } }
        let splitGroups = plan.splits.sorted { $0.key < $1.key }
        let expectedNames = expectedActivityNames(for: plan)
        let schemeSignature = "\(ScreenTimeSharedConstants.monitoringSchemeVersion)#\(plan.signature)"

        // When the counted apps change, yesterday's watermarks would keep the old,
        // higher totals. `includesPastActivity` (17.4+) lets us recount from zero.
        var didReset = false
        let previousMembership = storageDefaults.string(forKey: ScreenTimeSharedConstants.monitoringMembershipSignatureKey)
        if #available(iOS 17.4, *), plan.signature != previousMembership ?? rawPlan.signature {
            ScreenTimeMonitorBridge.resetTodayLog()
            didReset = true
        }
        storageDefaults.set(plan.signature, forKey: ScreenTimeSharedConstants.monitoringMembershipSignatureKey)
        let currentActiveNames = Set(center.activities.map(\.rawValue))

        // Avoid tearing down and restarting already-active schedules on routine app
        // launches (which would trigger an unnecessary catch-up burst every launch),
        // unless today's monitor log is still empty and needs an initial catch-up.
        if !forceRestart &&
           !didReset &&
           storageDefaults.string(forKey: ScreenTimeSharedConstants.monitoringSchemeSignatureKey) == schemeSignature &&
           !expectedNames.isEmpty &&
           expectedNames.isSubset(of: currentActiveNames) &&
           ScreenTimeMonitorBridge.liveTotals() != nil {
            isMonitoringActive = true
            let workCount = hasWork ? tiers.flatMap { $0 }.count : 0
            let relaxCount = hasRelax ? tiers.flatMap { $0 }.count : 0
            MonitorScheduleDiagnostics.save(MonitorScheduleDiagnostics(
                updatedAt: Date(),
                attemptedSchedules: expectedNames.sorted(),
                succeededSchedules: expectedNames.sorted(),
                failedSchedules: [:],
                activeCenterActivities: currentActiveNames.sorted(),
                workEventCount: workCount,
                relaxEventCount: relaxCount
            ))
            lastDiagnosticMessage = "Screen Time monitoring already active (\(expectedNames.count) schedules: \(workCount) work / \(relaxCount) relax milestones)."
            return false
        }

        func buildEvents(prefix: String, milestones: [Int], ids: Set<String>) -> [DeviceActivityEvent.Name: DeviceActivityEvent] {
            let apps = Set(ids.compactMap { appTokensByStableID[$0] })
            let categories = Set(ids.compactMap { categoryTokensByStableID[$0] })
            let webDomains = Set(ids.compactMap { webDomainTokensByStableID[$0] })
            guard !apps.isEmpty || !categories.isEmpty || !webDomains.isEmpty else {
                return [:]
            }
            var built: [DeviceActivityEvent.Name: DeviceActivityEvent] = [:]
            for mins in milestones {
                let name = DeviceActivityEvent.Name("\(prefix)_\(mins)m")
                if #available(iOS 17.4, *) {
                    built[name] = DeviceActivityEvent(
                        applications: apps,
                        categories: categories,
                        webDomains: webDomains,
                        threshold: DateComponents(minute: mins),
                        includesPastActivity: true
                    )
                } else {
                    built[name] = DeviceActivityEvent(
                        applications: apps,
                        categories: categories,
                        webDomains: webDomains,
                        threshold: DateComponents(minute: mins)
                    )
                }
            }
            return built
        }

        center.stopMonitoring([.dailyBalance] + workActivityNames + relaxActivityNames + splitActivityNames.flatMap { $0 })

        var attemptedSchedules: [String] = []
        var succeededSchedules: [String] = []
        var failedSchedules: [String: String] = [:]
        var totalWorkEvents = 0
        var totalRelaxEvents = 0

        for (idx, tier) in tiers.enumerated() {
            if idx < workActivityNames.count {
                let activityName = workActivityNames[idx]
                let events = buildEvents(prefix: "work", milestones: tier, ids: plan.work)
                if !events.isEmpty {
                    attemptedSchedules.append(activityName.rawValue)
                    do {
                        try center.startMonitoring(activityName, during: schedule, events: events)
                        succeededSchedules.append(activityName.rawValue)
                        totalWorkEvents += events.count
                    } catch {
                        failedSchedules[activityName.rawValue] = error.localizedDescription
                    }
                }
            }
            if idx < relaxActivityNames.count {
                let activityName = relaxActivityNames[idx]
                let events = buildEvents(prefix: "relax", milestones: tier, ids: plan.relax)
                if !events.isEmpty {
                    attemptedSchedules.append(activityName.rawValue)
                    do {
                        try center.startMonitoring(activityName, during: schedule, events: events)
                        succeededSchedules.append(activityName.rawValue)
                        totalRelaxEvents += events.count
                    } catch {
                        failedSchedules[activityName.rawValue] = error.localizedDescription
                    }
                }
            }
        }

        for (group, names) in zip(splitGroups, splitActivityNames) {
            for (activityName, tier) in zip(names, ScreenTimeSharedConstants.splitMilestoneTiers) {
                let events = buildEvents(prefix: "split\(group.key)", milestones: tier, ids: group.value)
                guard !events.isEmpty else { continue }
                attemptedSchedules.append(activityName.rawValue)
                do {
                    try center.startMonitoring(activityName, during: schedule, events: events)
                    succeededSchedules.append(activityName.rawValue)
                } catch {
                    failedSchedules[activityName.rawValue] = error.localizedDescription
                }
            }
        }

        if failedSchedules.isEmpty {
            storageDefaults.set(schemeSignature, forKey: ScreenTimeSharedConstants.monitoringSchemeSignatureKey)
        } else {
            storageDefaults.removeObject(forKey: ScreenTimeSharedConstants.monitoringSchemeSignatureKey)
        }

        let activeActivities = center.activities.map(\.rawValue).sorted()
        MonitorScheduleDiagnostics.save(MonitorScheduleDiagnostics(
            updatedAt: Date(),
            attemptedSchedules: attemptedSchedules,
            succeededSchedules: succeededSchedules,
            failedSchedules: failedSchedules,
            activeCenterActivities: activeActivities,
            workEventCount: totalWorkEvents,
            relaxEventCount: totalRelaxEvents
        ))

        if !succeededSchedules.isEmpty {
            isMonitoringActive = true
            if failedSchedules.isEmpty {
                lastDiagnosticMessage = "Screen Time monitoring active: \(succeededSchedules.count)/\(attemptedSchedules.count) schedules (\(totalWorkEvents) work / \(totalRelaxEvents) relax milestones)."
            } else {
                lastDiagnosticMessage = "Partial monitoring: \(succeededSchedules.count)/\(attemptedSchedules.count) schedules started (\(failedSchedules.count) failed)."
            }
        } else if !failedSchedules.isEmpty {
            isMonitoringActive = false
            lastDiagnosticMessage = "Monitoring start failed: \(failedSchedules.values.first ?? "Unknown error")"
        } else {
            isMonitoringActive = false
            lastDiagnosticMessage = "Select Work or Relax apps in Screen Time to start milestone tracking."
        }
        return didReset
        #else
        return false
        #endif
    }

    /// Re-registers only when what the monitor should count, or the milestone
    /// scheme, differs from what is running. Cheap to call on every data change.
    public func refreshMonitoring(into store: AppDataStore) {
        #if canImport(FamilyControls) && os(iOS)
        guard systemAuthorizationApproved else { return }
        let plan = monitorPlans().plan
        let signature = "\(ScreenTimeSharedConstants.monitoringSchemeVersion)#\(plan.signature)"
        let active = Set(DeviceActivityCenter().activities.map(\.rawValue))
        guard storageDefaults.string(forKey: ScreenTimeSharedConstants.monitoringSchemeSignatureKey) != signature ||
              !expectedActivityNames(for: plan).isSubset(of: active) else { return }
        if startDailyMonitoring() {
            store.clearTodayMonitorBuckets()
        }
        #endif
    }

    #if canImport(FamilyControls) && os(iOS)
    /// What to count now, and what the bare selections alone would count.
    private func monitorPlans() -> (plan: MonitorTokenPlan, rawPlan: MonitorTokenPlan) {
        func ids(_ selection: FamilyActivitySelection) -> Set<String> {
            Set(selection.applicationTokens.map { deterministicID(for: $0, kind: "app") }
                + selection.categoryTokens.map { deterministicID(for: $0, kind: "cat") }
                + selection.webDomainTokens.map { deterministicID(for: $0, kind: "web") })
        }
        let key = ScreenTimeSharedConstants.roleOverridesKey
        var overrides = (UserDefaults.standard.dictionary(forKey: key) as? [String: String]) ?? [:]
        overrides.merge((storageDefaults.dictionary(forKey: key) as? [String: String]) ?? [:]) { _, shared in shared }
        let work = ids(workSelection)
        let relax = ids(relaxSelection)
        let excluded = ids(excludedSelection)
        return (
            MonitorTokenPlan.make(
                work: work,
                relax: relax,
                excluded: excluded,
                roleOverrides: overrides,
                workSplits: SharedHostConfigBridge.load().appWorkSplits ?? [:]
            ),
            MonitorTokenPlan.make(work: work, relax: relax, excluded: excluded, roleOverrides: [:], workSplits: [:])
        )
    }

    private func expectedActivityNames(for plan: MonitorTokenPlan) -> Set<String> {
        var names: [String] = []
        if !plan.work.isEmpty { names += ScreenTimeSharedConstants.workDailyActivityNames }
        if !plan.relax.isEmpty { names += ScreenTimeSharedConstants.relaxDailyActivityNames }
        names += ScreenTimeSharedConstants.splitDailyActivityNames.prefix(plan.splits.count).flatMap { $0 }
        return Set(names)
    }
    #endif

    private func loadSavedSelections() {
        #if canImport(FamilyControls) && os(iOS)
        let decoder = PropertyListDecoder()
        let defaults = storageDefaults

        func populateMaps(from sel: FamilyActivitySelection) {
            for token in sel.applicationTokens {
                appTokensByStableID[deterministicID(for: token, kind: "app")] = token
            }
            for token in sel.categoryTokens {
                categoryTokensByStableID[deterministicID(for: token, kind: "cat")] = token
            }
            for token in sel.webDomainTokens {
                webDomainTokensByStableID[deterministicID(for: token, kind: "web")] = token
            }
        }

        func loadSelection(forKey key: String) -> FamilyActivitySelection? {
            if let data = defaults.data(forKey: key),
               let sel = try? decoder.decode(FamilyActivitySelection.self, from: data) {
                return sel
            }
            // Migrate any pre-App-Group selections stored in UserDefaults.standard
            if defaults !== UserDefaults.standard,
               let legacyData = UserDefaults.standard.data(forKey: key),
               let legacySel = try? decoder.decode(FamilyActivitySelection.self, from: legacyData) {
                defaults.set(legacyData, forKey: key)
                return legacySel
            }
            return nil
        }

        if let sel = loadSelection(forKey: Self.workSelectionKey) {
            workSelection = sel
            populateMaps(from: sel)
        }
        if let sel = loadSelection(forKey: Self.relaxSelectionKey) {
            relaxSelection = sel
            populateMaps(from: sel)
        }
        if let sel = loadSelection(forKey: Self.excludedSelectionKey) {
            excludedSelection = sel
            populateMaps(from: sel)
        }
        #endif
    }

    public var totalSelectedSystemTokensCount: Int {
        #if canImport(FamilyControls) && os(iOS)
        return workSelection.applicationTokens.count
            + workSelection.categoryTokens.count
            + workSelection.webDomainTokens.count
            + relaxSelection.applicationTokens.count
            + relaxSelection.categoryTokens.count
            + relaxSelection.webDomainTokens.count
            + excludedSelection.applicationTokens.count
            + excludedSelection.categoryTokens.count
            + excludedSelection.webDomainTokens.count
        #else
        return 0
        #endif
    }
}

#if canImport(FamilyControls) && os(iOS)
public extension DeviceActivityName {
    static let dailyBalance = Self(ScreenTimeSharedConstants.legacyDailyActivityName)
    static let dailyWorkBalance = Self(ScreenTimeSharedConstants.workDailyActivityName)
    static let dailyRelaxBalance = Self(ScreenTimeSharedConstants.relaxDailyActivityName)
}

/// The native Screen Time report shows real usage, including apps that the monitor
/// thresholds miss. Pass the launch argument `--local-ui` to fall back to the in-app
/// screens if the report extension ever fails to start.
public enum DeviceActivityReportAvailability {
    public static var isEnabled: Bool {
        !ProcessInfo.processInfo.arguments.contains("--local-ui")
    }
}

public extension DeviceActivityReport.Context {
    static let dailyRatioOverview = Self(ScreenTimeSharedConstants.reportContextName)
    static let dailyRatioOverviewFlush = Self(ScreenTimeSharedConstants.reportFlushContextName)
    static let appClasses = Self(ScreenTimeSharedConstants.appClassesContextName)
    static let dailyFullReport = Self(ScreenTimeSharedConstants.fullReportContextName)
    static let dailyFullReportFlush = Self(ScreenTimeSharedConstants.fullReportFlushContextName)
    static let trendsDistribution = Self(ScreenTimeSharedConstants.trendsDistributionContextName)
    static let trendsWorkDistribution = Self(ScreenTimeSharedConstants.trendsWorkDistributionContextName)
    static let trendsRelaxDistribution = Self(ScreenTimeSharedConstants.trendsRelaxDistributionContextName)
    static let trendsDistributionFull = Self(ScreenTimeSharedConstants.trendsFullDistributionContextName)
}
#endif

// MARK: - Privacy-Preserving Apple Token Rendering Views

/// Unified native Apple Screen Time token row header rendering icon and localized title in a single remote pass
/// with zero clipping or font overrides that could collapse Apple's out-of-process `Label(token)`.
public struct SystemTokenRowLabel: View {
    @EnvironmentObject private var screenTimeService: ScreenTimeAuthorizationService

    public let tokenID: String
    public let fallbackName: String
    public let fallbackSymbol: String
    public let tintColor: Color

    public init(tokenID: String, fallbackName: String, fallbackSymbol: String, tintColor: Color) {
        self.tokenID = tokenID
        self.fallbackName = fallbackName
        self.fallbackSymbol = fallbackSymbol
        self.tintColor = tintColor
    }

    public var body: some View {
        #if canImport(FamilyControls) && os(iOS)
        if screenTimeService.systemAuthorizationApproved {
            if let appToken = screenTimeService.appTokensByStableID[tokenID] {
                tokenRow(Label(appToken))
            } else if let catToken = screenTimeService.categoryTokensByStableID[tokenID] {
                tokenRow(Label(catToken))
            } else if let webToken = screenTimeService.webDomainTokensByStableID[tokenID] {
                tokenRow(Label(webToken))
            } else {
                fallbackRow
            }
        } else {
            fallbackRow
        }
        #else
        fallbackRow
        #endif
    }

    /// The host cannot read a token's name, so Apple's label is styled to match.
    private func tokenRow<Content: View>(_ label: Content) -> some View {
        label
            .labelStyle(.titleAndIcon)
            .font(BrandTheme.rowNameFont)
            .foregroundStyle(BrandTheme.textPrimary)
            .lineLimit(1)
            .truncationMode(.tail)
    }

    private var fallbackRow: some View {
        HStack(spacing: AppRowMetrics.spacing) {
            Image(systemName: fallbackSymbol)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(tintColor)
                .frame(width: AppRowMetrics.iconSize, height: AppRowMetrics.iconSize)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(tintColor.opacity(0.14))
                )

            Text(AppNameResolver.displayName(fallbackName))
                .font(BrandTheme.rowNameFont)
                .foregroundStyle(BrandTheme.textPrimary)
                .lineLimit(1)
                .truncationMode(.tail)
        }
    }
}

/// Renders the real app title, category title, or web domain when system authorization is approved,
/// or a clean readable title fallback on Personal Team / Simulator builds.
public struct SystemTokenTitleView: View {
    @EnvironmentObject private var screenTimeService: ScreenTimeAuthorizationService

    public let tokenID: String
    public let fallbackName: String
    public let font: Font
    public let color: Color

    public init(tokenID: String, fallbackName: String, font: Font, color: Color) {
        self.tokenID = tokenID
        self.fallbackName = fallbackName
        self.font = font
        self.color = color
    }

    public var body: some View {
        #if canImport(FamilyControls) && os(iOS)
        if screenTimeService.systemAuthorizationApproved {
            if let appToken = screenTimeService.appTokensByStableID[tokenID] {
                Label(appToken)
                    .labelStyle(.titleOnly)
            } else if let catToken = screenTimeService.categoryTokensByStableID[tokenID] {
                Label(catToken)
                    .labelStyle(.titleOnly)
            } else if let webToken = screenTimeService.webDomainTokensByStableID[tokenID] {
                Label(webToken)
                    .labelStyle(.titleOnly)
            } else {
                Text(fallbackName)
                    .font(font)
                    .foregroundStyle(color)
                    .lineLimit(1)
            }
        } else {
            Text(fallbackName)
                .font(font)
                .foregroundStyle(color)
                .lineLimit(1)
        }
        #else
        Text(fallbackName)
            .font(font)
            .foregroundStyle(color)
            .lineLimit(1)
        #endif
    }
}

/// Lightweight pulsing skeleton loader shown while Apple's ExtensionKit `DeviceActivityReport`
/// initializes or resolves Screen Time usage across devices.
/// Uses `PhaseAnimator` scoped strictly to skeleton opacity so zero repeating animations ever leak into `UINavigationBar` toolbar buttons!
public struct ScreenTimeReportSkeletonView: View {
    public let rowCount: Int
    public let showsHeroCards: Bool

    public init(rowCount: Int = 4, showsHeroCards: Bool = false) {
        self.rowCount = rowCount
        self.showsHeroCards = showsHeroCards
    }

    public var body: some View {
        PhaseAnimator([false, true]) { pulse in
            VStack(alignment: .leading, spacing: 18) {
                if showsHeroCards {
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .fill(BrandTheme.surfaceGraphite)
                        .frame(height: 256)
                        .opacity(pulse ? 0.85 : 0.45)

                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .fill(BrandTheme.surfaceGraphite)
                        .frame(height: 210)
                        .opacity(pulse ? 0.85 : 0.45)
                }

                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        ForEach(0..<3, id: \.self) { _ in
                            VStack(alignment: .leading, spacing: 5) {
                                skeletonBlock(width: 44, height: 9, pulse: pulse)
                                skeletonBlock(width: 68, height: 22, pulse: pulse)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }

                    skeletonBlock(width: .infinity, height: 4, cornerRadius: 2, pulse: pulse)

                    HStack(spacing: 6) {
                        skeletonBlock(width: 64, height: 18, cornerRadius: 9, pulse: pulse)
                        skeletonBlock(width: 72, height: 18, cornerRadius: 9, pulse: pulse)
                    }

                    Rectangle()
                        .fill(BrandTheme.divider)
                        .frame(height: 0.5)

                    VStack(spacing: 12) {
                        ForEach(0..<rowCount, id: \.self) { index in
                            HStack(spacing: 10) {
                                skeletonBlock(width: 26, height: 26, cornerRadius: 7, pulse: pulse)
                                skeletonBlock(width: index.isMultiple(of: 2) ? 132 : 98, height: 14, pulse: pulse)
                                Spacer()
                                skeletonBlock(width: 48, height: 18, cornerRadius: 9, pulse: pulse)
                                skeletonBlock(width: 38, height: 14, pulse: pulse)
                            }
                        }
                    }
                }

                Spacer(minLength: 0)
            }
        } animation: { _ in
            .easeInOut(duration: 0.95)
        }
    }

    private func skeletonBlock(width: CGFloat, height: CGFloat, cornerRadius: CGFloat = 6, pulse: Bool) -> some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(BrandTheme.raisedSurface)
            .frame(maxWidth: width == .infinity ? .infinity : width)
            .frame(height: height)
            .opacity(pulse ? 0.82 : 0.36)
    }
}

#if canImport(UIKit) && os(iOS)
/// Enables UIKit's native `UINavigationController.interactivePopGestureRecognizer` safely (`viewControllers.count > 1`)
/// even when `.toolbar(.hidden, for: .navigationBar)` is applied on pushed destinations.
public struct InteractivePopGestureEnabler: UIViewControllerRepresentable {
    public init() {}

    public func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    public func makeUIViewController(context: Context) -> PopAnchorViewController {
        let vc = PopAnchorViewController()
        vc.coordinator = context.coordinator
        return vc
    }

    public func updateUIViewController(_ uiViewController: PopAnchorViewController, context: Context) {
        uiViewController.coordinator = context.coordinator
        uiViewController.configurePopGesture()
    }

    public final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        weak var navigationController: UINavigationController?

        public func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let nav = navigationController else { return false }
            return nav.viewControllers.count > 1
        }
    }

    public final class PopAnchorViewController: UIViewController {
        weak var coordinator: Coordinator?

        public override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            configurePopGesture()
        }

        public override func didMove(toParent parent: UIViewController?) {
            super.didMove(toParent: parent)
            configurePopGesture()
        }

        func configurePopGesture() {
            DispatchQueue.main.async { [weak self] in
                guard let self, let nav = self.navigationController else { return }
                self.coordinator?.navigationController = nav
                nav.interactivePopGestureRecognizer?.isEnabled = true
                nav.interactivePopGestureRecognizer?.delegate = self.coordinator
            }
        }
    }
}
#endif

/// Host-app representation for presenting Apple's native iOS 26 Liquid Glass classification sheet (`image2.png`).
public struct HostEditableAppItem: Identifiable, Equatable {
    public let id: String
    public let stableTokenID: String
    public let displayName: String
    public let symbolName: String
    public let deviceBadge: String
    public let durationMinutes: Int
    public let currentClass: AppCategoryClass

    public init(
        stableTokenID: String,
        displayName: String,
        symbolName: String,
        deviceBadge: String,
        durationMinutes: Int,
        currentClass: AppCategoryClass
    ) {
        self.id = stableTokenID
        self.stableTokenID = stableTokenID
        self.displayName = displayName
        self.symbolName = symbolName
        self.deviceBadge = deviceBadge
        self.durationMinutes = durationMinutes
        self.currentClass = currentClass
    }
}

/// Native bottom sheet for one app: classification and a Work / Relax time split.
public struct HostAppNativeRoleSheet: View {
    @EnvironmentObject private var store: AppDataStore

    public let item: HostEditableAppItem
    @State private var selectedClass: AppCategoryClass
    @State private var tab: SheetTab = .classify
    @State private var workPercent: Double = 50.0
    @State private var lastHapticStep: Int = -1

    private enum SheetTab: String, CaseIterable, Identifiable {
        case classify = "Classify"
        case split = "Split Time"
        var id: String { rawValue }
    }

    public init(item: HostEditableAppItem) {
        self.item = item
        self._selectedClass = State(initialValue: item.currentClass == .excluded ? .unclassified : item.currentClass)
    }

    /// Same card height as the report's `AppRoleNativeBottomSheet`, which adds
    /// its tab bar clearance on top. This sheet is above the tab bar, so adds none.
    /// One height for both tabs: the sheet does not jump when the tab changes.
    static let detentHeight: CGFloat = 520

    private let selectableOptions: [AppCategoryClass] = [.work, .relax, .unclassified]

    private func tint(for cls: AppCategoryClass) -> Color {
        switch cls {
        case .work: return BrandTheme.workGreen
        case .relax: return BrandTheme.alertRed
        case .unclassified, .excluded: return BrandTheme.textSecondary
        }
    }

    private var totalMinutes: Int { item.durationMinutes }
    private var workMinutes: Int { Int((Double(totalMinutes) * workPercent / 100.0).rounded()) }
    private var relaxMinutes: Int { max(0, totalMinutes - workMinutes) }

    public var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Mode", selection: $tab) {
                        ForEach(SheetTab.allCases) { sheetTab in
                            Text(sheetTab.rawValue).tag(sheetTab)
                        }
                    }
                    .pickerStyle(.segmented)
                    .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                    .listRowBackground(Color.clear)
                }

                Section {
                    HStack(spacing: 12) {
                        SystemTokenRowLabel(
                            tokenID: item.stableTokenID,
                            fallbackName: item.displayName,
                            fallbackSymbol: item.symbolName,
                            tintColor: tint(for: selectedClass)
                        )

                        Spacer(minLength: 8)

                        Text(DurationFormatting.shortHoursMinutes(minutes: item.durationMinutes))
                            .font(BrandTheme.secondaryFont(size: 15, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }

                    LabeledContent {
                        Text(selectedClass.displayName)
                            .font(BrandTheme.secondaryFont(size: 15, weight: .semibold))
                            .foregroundStyle(tint(for: selectedClass))
                    } label: {
                        Text("Counts as")
                            .font(BrandTheme.secondaryFont(size: 17))
                    }
                }

                if tab == .classify {
                    Section {
                        ForEach(selectableOptions, id: \.self) { option in
                            classificationRow(option)
                        }
                    }
                } else {
                    Section {
                        splitTimeSection
                    }
                }
            }
            .listStyle(.insetGrouped)
            .listSectionSpacing(.compact)
            .scrollBounceBehavior(.basedOnSize)
            .contentMargins(.top, 4, for: .scrollContent)
            .navigationTitle(tab == .classify ? "Classify Activity" : "Split Time")
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.height(Self.detentHeight), .large])
        .presentationDragIndicator(.visible)
        .onAppear {
            if let saved = store.workSplitPercent(for: item.stableTokenID) {
                workPercent = saved
            } else {
                workPercent = defaultWorkPercent(for: selectedClass)
            }
        }
    }

    /// A plain class means all Work or all Relax; unclassified stays even.
    private func defaultWorkPercent(for cls: AppCategoryClass) -> Double {
        switch cls {
        case .work: return 100
        case .relax: return 0
        default: return 50
        }
    }

    private func classificationRow(_ option: AppCategoryClass) -> some View {
        Button {
            HapticManager.selection()
            selectedClass = option
            store.setClassification(for: item.stableTokenID, to: option)
            // Choosing a class clears a saved split, so the split card follows the class.
            workPercent = defaultWorkPercent(for: option)
            MultiDeviceReportBridge.saveRoleOverrideFromHostApp(
                stableKey: item.stableTokenID,
                roleRawValue: option.displayName
            )
        } label: {
            HStack(spacing: 12) {
                Image(systemName: option.symbolName)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(tint(for: option))
                    .frame(width: 26, height: 26)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(tint(for: option).opacity(0.14))
                    )

                Text(option.displayName)
                    .font(BrandTheme.secondaryFont(size: 17))
                    .foregroundStyle(.primary)

                Spacer(minLength: 4)

                if option == selectedClass {
                    Image(systemName: "checkmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.tint)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var splitTimeSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("WORK")
                        .font(BrandTheme.captionFont(size: 11, weight: .bold))
                        .foregroundStyle(BrandTheme.workGreen)
                    Text(DurationFormatting.shortHoursMinutes(minutes: workMinutes))
                        .font(BrandTheme.roundedMetricFont(size: 20, weight: .bold))
                        .foregroundStyle(BrandTheme.workGreen)
                        .monospacedDigit()
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text("RELAX")
                        .font(BrandTheme.captionFont(size: 11, weight: .bold))
                        .foregroundStyle(BrandTheme.alertRed)
                    Text(DurationFormatting.shortHoursMinutes(minutes: relaxMinutes))
                        .font(BrandTheme.roundedMetricFont(size: 20, weight: .bold))
                        .foregroundStyle(BrandTheme.alertRed)
                        .monospacedDigit()
                }
            }

            Slider(
                value: Binding(
                    get: { workPercent },
                    set: { newVal in
                        workPercent = newVal
                        let step = Int(newVal / 10.0)
                        if step != lastHapticStep {
                            lastHapticStep = step
                            HapticManager.rigidTick()
                        }
                    }
                ),
                in: 0...100,
                step: 1,
                onEditingChanged: { editing in
                    if !editing {
                        store.setAppWorkSplit(for: item.stableTokenID, workPercent: workPercent)
                        HapticManager.lightTick()
                    }
                }
            )
            .tint(BrandTheme.workGreen)
            .accessibilityLabel("Work and relax split")
            .accessibilityIdentifier("Work and relax split")
            .accessibilityValue("\(Int(workPercent.rounded())) percent work")

            Text("Slide to set how much of \(DurationFormatting.shortHoursMinutes(minutes: totalMinutes)) counts as work (left) or relax (right).")
                .font(BrandTheme.captionFont(size: 13))
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)

        HStack {
            Button("Use app category") {
                HapticManager.selection()
                store.setAppWorkSplit(for: item.stableTokenID, workPercent: nil)
                workPercent = defaultWorkPercent(for: selectedClass)
            }
            .font(BrandTheme.secondaryFont(size: 17))

            Spacer()

            Text("\(Int(workPercent.rounded()))% work")
                .font(BrandTheme.captionFont(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
    }
}

/// Hosts Apple's ExtensionKit `DeviceActivityReport` spanning full screen on physical devices
/// with a 7-day `.hourly` + `users: .all, devices: .all` window so MacBook Air + iPhone + iPad Ratio,
/// 24-Hour Activity Rhythm, day stepping, and Live Screen Time Report render in one unified `ScrollView`.
public struct EmbeddableScreenTimeReportView: View {
    @EnvironmentObject private var screenTimeService: ScreenTimeAuthorizationService
    @EnvironmentObject private var store: AppDataStore
    public let selectedDate: Date
    public let isFullScreen: Bool
    public let reloadToken: Int
    /// True when no floating tab bar covers the sheet's bottom edge, so the
    /// report's sheets must not leave an empty strip for it.
    public let sheetIsFlushWithBottom: Bool
    public init(
        selectedDate: Date,
        isFullScreen: Bool = false,
        reloadToken: Int = 0,
        sheetIsFlushWithBottom: Bool = false
    ) {
        self.selectedDate = selectedDate
        self.isFullScreen = isFullScreen
        self.reloadToken = reloadToken
        self.sheetIsFlushWithBottom = sheetIsFlushWithBottom
    }

    public var body: some View {
        #if canImport(FamilyControls) && os(iOS) && !targetEnvironment(simulator)
        if DeviceActivityReportAvailability.isEnabled, screenTimeService.systemAuthorizationApproved {
            let cal = Calendar.current
            let dayStart = cal.startOfDay(for: selectedDate)
            let dayEnd = cal.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart.addingTimeInterval(86_400)
            // The Overview steps through days inside the report, so it gets the week.
            let weekStart = isFullScreen
                ? dayStart
                : (cal.date(byAdding: .day, value: -6, to: dayStart) ?? dayStart)
            let filter = DeviceActivityFilter(
                segment: .hourly(during: DateInterval(start: weekStart, end: dayEnd)),
                users: .all,
                devices: .all
            )

            ZStack(alignment: .topLeading) {
                ScreenTimeReportSkeletonView(
                    rowCount: isFullScreen ? 8 : 5,
                    showsHeroCards: !isFullScreen
                )
                .padding(.horizontal, BrandTheme.screenGutter)
                .padding(.top, 10)

                if isFullScreen {
                    DeviceActivityReport(
                        sheetIsFlushWithBottom ? .dailyFullReportFlush : .dailyFullReport,
                        filter: filter
                    )
                    .id("full-\(dayStart.timeIntervalSince1970)-\(reloadToken)-\(store.hostConfigRevision)-\(sheetIsFlushWithBottom)")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    DeviceActivityReport(
                        sheetIsFlushWithBottom ? .dailyRatioOverviewFlush : .dailyRatioOverview,
                        filter: filter
                    )
                    .id("overview-\(weekStart.timeIntervalSince1970)-\(dayEnd.timeIntervalSince1970)-\(reloadToken)-\(store.hostConfigRevision)-\(sheetIsFlushWithBottom)")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .ignoresSafeArea(edges: .bottom)
        }
        #else
        EmptyView()
        #endif
    }
}

/// Hosts Apple's ExtensionKit `DeviceActivityReport` for Trends across all synced devices.
/// It asks Screen Time for hourly segments for 7 days or fewer, and daily segments for wider ranges.
public struct EmbeddableTrendsDistributionReportView: View {
    @EnvironmentObject private var screenTimeService: ScreenTimeAuthorizationService
    @EnvironmentObject private var store: AppDataStore
    public let startDate: Date
    public let endDate: Date
    public let isExpanded: Bool
    public let reloadToken: Int
    public init(
        startDate: Date,
        endDate: Date,
        isExpanded: Bool = false,
        reloadToken: Int = 0
    ) {
        self.startDate = startDate
        self.endDate = endDate
        self.isExpanded = isExpanded
        self.reloadToken = reloadToken
    }

    /// Hourly segments keep each hour's real time, but they cost about 2.5 s over 28 days
    /// on a physical iPhone. So recent ranges ask hourly, and wider ranges ask daily.
    private func trendsFilter(startDate: Date) -> DeviceActivityFilter {
        let cal = Calendar.current
        let endStart = cal.startOfDay(for: Date())
        let normEnd = cal.date(byAdding: .day, value: 1, to: endStart) ?? endStart.addingTimeInterval(86_400)
        let rangeStart = cal.startOfDay(for: startDate)
        let requestedDays = max(1, (cal.dateComponents([.day], from: rangeStart, to: endStart).day ?? 29) + 1)
        let dayCount = min(30, requestedDays)
        let isHourly = dayCount <= 7
        let windowStart = isHourly
            ? rangeStart
            : (cal.date(byAdding: .day, value: -(dayCount - 1), to: endStart) ?? endStart)
        let interval = DateInterval(start: windowStart, end: normEnd)
        if isHourly {
            return DeviceActivityFilter(segment: .hourly(during: interval), users: .all, devices: .all)
        }
        return DeviceActivityFilter(segment: .daily(during: interval), users: .all, devices: .all)
    }

    public var body: some View {
        #if canImport(FamilyControls) && os(iOS) && !targetEnvironment(simulator)
        if DeviceActivityReportAvailability.isEnabled, screenTimeService.systemAuthorizationApproved {
            let filter = trendsFilter(startDate: startDate)

            ZStack(alignment: .topLeading) {
                ScreenTimeReportSkeletonView(
                    rowCount: isExpanded ? 8 : 4,
                    showsHeroCards: !isExpanded
                )
                .padding(.horizontal, BrandTheme.screenGutter)
                .padding(.top, 10)

                if isExpanded {
                    DeviceActivityReport(.trendsDistributionFull, filter: filter)
                        .id("trends-full-\(startDate.timeIntervalSince1970)-\(endDate.timeIntervalSince1970)-\(reloadToken)-\(store.hostConfigRevision)")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    DeviceActivityReport(.trendsDistribution, filter: filter)
                        .id("trends-dashboard-\(startDate.timeIntervalSince1970)-\(endDate.timeIntervalSince1970)-\(reloadToken)-\(store.hostConfigRevision)")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .ignoresSafeArea(edges: .bottom)
        }
        #else
        EmptyView()
        #endif
    }
}
