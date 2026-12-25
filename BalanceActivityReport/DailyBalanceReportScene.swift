import AudioToolbox
import CryptoKit
import DeviceActivity
import ExtensionKit
import FamilyControls
import ManagedSettings
import SwiftUI
import UIKit

extension DeviceActivityReport.Context {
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

enum ReportItemRole: String, CaseIterable, Hashable, Identifiable {
    case work = "Work"
    case relax = "Relax"
    case unclassified = "Other"

    var id: String { rawValue }

    var splitRole: SplitRole {
        switch self {
        case .work: return .work
        case .relax: return .relax
        case .unclassified: return .unclassified
        }
    }

    var tintColor: Color {
        switch self {
        case .work: return ReportBrandTheme.workGreen
        case .relax: return ReportBrandTheme.alertRed
        case .unclassified: return ReportBrandTheme.textSecondary
        }
    }

    var badgeColor: Color {
        tintColor
    }

    var symbolName: String {
        switch self {
        case .work: return "briefcase.fill"
        case .relax: return "cup.and.saucer.fill"
        case .unclassified: return "square.grid.2x2.fill"
        }
    }
}

enum ReportScopeFilter: String, CaseIterable, Identifiable {
    case all = "All"
    case work = "Work"
    case relax = "Relax"
    case other = "Other"

    var id: String { rawValue }

    var role: ReportItemRole? {
        switch self {
        case .all: return nil
        case .work: return .work
        case .relax: return .relax
        case .other: return .unclassified
        }
    }
}

enum ReportTokenPayload: Hashable {
    case app(ApplicationToken)
    case webDomain(WebDomainToken)
    case externalApp(name: String, symbol: String)
    case externalWeb(domain: String)
}

struct ReportActivityRow: Identifiable, Hashable {
    let id: String
    let stableKey: String
    let displayTitleHint: String
    let displayTitleOverride: String?
    let payload: ReportTokenPayload
    let role: ReportItemRole
    let deviceLabel: String
    let deviceSymbol: String
    let durationSeconds: TimeInterval
    let pickupsCount: Int
    let isWebsite: Bool
    let hourlySeconds: [Int]
    let hourlySecondsByDayKey: [String: [Int]]
    let dailySecondsByDayKey: [String: Int]
    let dailyPickupsByDayKey: [String: Int]
    /// Share of this app's time that counts as Work, 0...100. `nil` means use the role.
    let workSplitPercent: Double?
}

// MARK: - UIKit Interactive Pop Gesture Enabler (Safe NavigationStack Edge Swipe)

struct ReportInteractivePopEnabler: UIViewControllerRepresentable {
    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIViewController(context: Context) -> PopAnchorViewController {
        let vc = PopAnchorViewController()
        vc.coordinator = context.coordinator
        return vc
    }

    func updateUIViewController(_ uiViewController: PopAnchorViewController, context: Context) {
        uiViewController.coordinator = context.coordinator
        uiViewController.configurePopGesture()
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        weak var navigationController: UINavigationController?

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let nav = navigationController else { return false }
            return nav.viewControllers.count > 1
        }
    }

    final class PopAnchorViewController: UIViewController {
        weak var coordinator: Coordinator?

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            configurePopGesture()
        }

        override func didMove(toParent parent: UIViewController?) {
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

// MARK: - Shared Multi-Device Screen Time Data Aggregation

enum ReportActivityAggregator {
    struct SavedSelections {
        var work: FamilyActivitySelection
        var relax: FamilyActivitySelection
        var excluded: FamilyActivitySelection
        var overrides: [String: ReportItemRole]
    }

    struct AggregationResult {
        let referenceDate: Date
        let latestSegmentDate: Date
        let observedDayKeys: [String]
        let workSeconds: TimeInterval
        let relaxSeconds: TimeInterval
        let unclassifiedSeconds: TimeInterval
        let hourlyWorkSeconds: [Int]
        let hourlyRelaxSeconds: [Int]
        let deviceNames: [String]
        let rows: [ReportActivityRow]
    }

    static func looksLikeBundleIdentifier(_ raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.contains("."), !trimmed.contains(" ") else { return false }
        let parts = trimmed.split(separator: ".").map { $0.lowercased() }
        guard parts.count >= 3 else { return false }
        let reverseDNSPrefixes: Set<String> = [
            "com", "org", "net", "io", "app", "dev", "co", "me", "ai",
            "edu", "gov", "us", "uk", "de", "jp", "cn", "tv", "gg", "xyz", "apple"
        ]
        return reverseDNSPrefixes.contains(parts[0])
    }

    static func humanizeIdentifier(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.contains("."), !trimmed.contains(" ") else { return trimmed }
        let lower = trimmed.lowercased()
        if lower.hasPrefix("com.nvidia.gfnpc") {
            return "GeForce NOW"
        }
        let parts = trimmed.split(separator: ".").map(String.init)
        guard parts.count >= 3 else { return trimmed }
        let genericSuffixes: Set<String> = [
            "app", "mac", "ios", "client", "helper", "mall", "desktop", "launcher", "macos"
        ]
        if let last = parts.last, !genericSuffixes.contains(last.lowercased()) {
            return last.prefix(1).uppercased() + last.dropFirst()
        }
        let vendor = parts[1]
        if parts.count == 3 {
            return vendor.prefix(1).uppercased() + vendor.dropFirst()
        }
        let product = parts[2]
        if genericSuffixes.contains(product.lowercased()) || product.lowercased() == vendor.lowercased() {
            return vendor.prefix(1).uppercased() + vendor.dropFirst()
        }
        return "\(vendor.prefix(1).uppercased() + vendor.dropFirst()) \(product.prefix(1).uppercased() + product.dropFirst())"
    }

    static func collect(
        from data: DeviceActivityResults<DeviceActivityData>
    ) async -> AggregationResult {
        let selections = loadSavedSelections()
        let appWorkSplits = SharedHostConfigBridge.load().appWorkSplits ?? [:]
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys

        var appKeyCache: [ApplicationToken: String] = [:]
        var webKeyCache: [WebDomainToken: String] = [:]

        func cachedAppKey(_ token: ApplicationToken) -> String {
            if let hit = appKeyCache[token] { return hit }
            let computed: String
            if let encoded = try? encoder.encode(token) {
                let hex = SHA256.hash(data: encoded).prefix(8).map { String(format: "%02x", $0) }.joined()
                computed = "token.fc.app.\(hex)"
            } else {
                computed = "token.fc.app.\(token.hashValue)"
            }
            appKeyCache[token] = computed
            return computed
        }

        func cachedWebKey(_ token: WebDomainToken) -> String {
            if let hit = webKeyCache[token] { return hit }
            let computed: String
            if let encoded = try? encoder.encode(token) {
                let hex = SHA256.hash(data: encoded).prefix(8).map { String(format: "%02x", $0) }.joined()
                computed = "token.fc.web.\(hex)"
            } else {
                computed = "token.fc.web.\(token.hashValue)"
            }
            webKeyCache[token] = computed
            return computed
        }

        func externalKey(prefix: String, identifier: String) -> String {
            let clean = Data(identifier.utf8)
            let hex = SHA256.hash(data: clean).prefix(8).map { String(format: "%02x", $0) }.joined()
            return "token.ext.\(prefix).\(hex)"
        }

        var workSeconds: TimeInterval = 0
        var relaxSeconds: TimeInterval = 0
        var unclassifiedSeconds: TimeInterval = 0
        var hourlyWork = Array(repeating: 0, count: 24)
        var hourlyRelax = Array(repeating: 0, count: 24)
        var observedDevices: [String] = []
        var observedDayKeySet: Set<String> = []
        var earliestSegmentDate: Date? = nil
        var latestSegmentDate: Date? = nil
        let calendar = Calendar.current

        struct AggregatedEntry {
            let stableKey: String
            let displayTitleHint: String
            let displayTitleOverride: String?
            let payload: ReportTokenPayload
            let role: ReportItemRole
            let deviceLabel: String
            let deviceSymbol: String
            var duration: TimeInterval
            var pickups: Int
            let isWebsite: Bool
            var hourlySeconds: [Int]
            var hourlySecondsByDayKey: [String: [Int]]
            var dailySecondsByDayKey: [String: Int]
            var dailyPickupsByDayKey: [String: Int]
            let workSplitPercent: Double?
        }

        var entriesByKey: [String: AggregatedEntry] = [:]

        func recordEntry(
            mapKey: String,
            stableKey: String,
            displayTitleHint: String,
            displayTitleOverride: String? = nil,
            payload: ReportTokenPayload,
            role: ReportItemRole,
            deviceLabel: String,
            deviceSymbol: String,
            duration: TimeInterval,
            pickups: Int,
            isWebsite: Bool,
            segmentStart: Date
        ) {
            let secs = Int(duration.rounded())
            let hour = ScreenTimeMonitorBridge.hourIndex(for: segmentStart, calendar: calendar)
            let dayKey = ScreenTimeMonitorBridge.dayKey(for: segmentStart, calendar: calendar)
            observedDayKeySet.insert(dayKey)

            switch role {
            case .work:
                workSeconds += duration
                hourlyWork[hour] += secs
            case .relax:
                relaxSeconds += duration
                hourlyRelax[hour] += secs
            case .unclassified:
                unclassifiedSeconds += duration
            }

            if var existing = entriesByKey[mapKey] {
                existing.duration += duration
                existing.pickups += pickups
                existing.hourlySeconds[hour] += secs
                var dayHourly = existing.hourlySecondsByDayKey[dayKey] ?? Array(repeating: 0, count: 24)
                dayHourly[hour] += secs
                existing.hourlySecondsByDayKey[dayKey] = dayHourly
                existing.dailySecondsByDayKey[dayKey, default: 0] += secs
                existing.dailyPickupsByDayKey[dayKey, default: 0] += pickups
                entriesByKey[mapKey] = existing
            } else {
                var hArr = Array(repeating: 0, count: 24)
                hArr[hour] = secs
                entriesByKey[mapKey] = AggregatedEntry(
                    stableKey: stableKey,
                    displayTitleHint: displayTitleHint,
                    displayTitleOverride: displayTitleOverride,
                    payload: payload,
                    role: role,
                    deviceLabel: deviceLabel,
                    deviceSymbol: deviceSymbol,
                    duration: duration,
                    pickups: pickups,
                    isWebsite: isWebsite,
                    hourlySeconds: hArr,
                    hourlySecondsByDayKey: [dayKey: hArr],
                    dailySecondsByDayKey: [dayKey: secs],
                    dailyPickupsByDayKey: [dayKey: pickups],
                    workSplitPercent: appWorkSplits[stableKey]
                )
            }
        }

        for await deviceData in data {
            let (deviceLabel, deviceSymbol) = describeDevice(deviceData.device)
            if !observedDevices.contains(deviceLabel) {
                observedDevices.append(deviceLabel)
            }

            for await segment in deviceData.activitySegments {
                let segStart = segment.dateInterval.start
                if earliestSegmentDate == nil || segStart < earliestSegmentDate! {
                    earliestSegmentDate = segStart
                }
                if latestSegmentDate == nil || segStart > latestSegmentDate! {
                    latestSegmentDate = segStart
                }
                observedDayKeySet.insert(ScreenTimeMonitorBridge.dayKey(for: segStart, calendar: calendar))

                for await categoryActivity in segment.categories {
                    let catToken = categoryActivity.category.token
                    let catName = categoryActivity.category.localizedDisplayName?.trimmingCharacters(in: .whitespacesAndNewlines)
                    var accountedCategoryDuration: TimeInterval = 0

                    for await appActivity in categoryActivity.applications {
                        let duration = appActivity.totalActivityDuration
                        guard duration > 0 else { continue }
                        accountedCategoryDuration += duration

                        let appName = appActivity.application.localizedDisplayName?.trimmingCharacters(in: .whitespacesAndNewlines)
                        let bundleID = appActivity.application.bundleIdentifier?.trimmingCharacters(in: .whitespacesAndNewlines)
                        let cleanAppName: String? = {
                            guard let appName, !appName.isEmpty else { return nil }
                            return looksLikeBundleIdentifier(appName) ? humanizeIdentifier(appName) : appName
                        }()
                        let rawHint = cleanAppName
                            ?? (bundleID?.isEmpty == false ? humanizeIdentifier(bundleID!) : nil)
                            ?? (catName?.isEmpty == false ? "\(catName!) (\(deviceLabel))" : "\(deviceLabel) App")

                        let titleOverride: String? = {
                            if let appName, !appName.isEmpty, looksLikeBundleIdentifier(appName) {
                                return humanizeIdentifier(appName)
                            }
                            if (appName == nil || appName?.isEmpty == true), let bundleID, !bundleID.isEmpty {
                                return humanizeIdentifier(bundleID)
                            }
                            // Synced macOS/iPad tokens not installed on this iPhone often render blank in Label(token).
                            if (appName == nil || appName?.isEmpty == true),
                               (bundleID == nil || bundleID?.isEmpty == true),
                               deviceSymbol != "iphone" {
                                return rawHint
                            }
                            return nil
                        }()

                        let payload: ReportTokenPayload
                        let sKey: String
                        let roleOpt: ReportItemRole?

                        if let token = appActivity.application.token {
                            payload = .app(token)
                            sKey = cachedAppKey(token)
                            roleOpt = classify(
                                appToken: token,
                                stableKey: sKey,
                                categoryToken: catToken,
                                selections: selections
                            )
                        } else {
                            payload = .externalApp(name: rawHint, symbol: deviceSymbol)
                            sKey = externalKey(prefix: "app", identifier: bundleID ?? rawHint)
                            roleOpt = classifyExternal(
                                stableKey: sKey,
                                categoryToken: catToken,
                                selections: selections
                            )
                        }

                        guard let role = roleOpt else { continue }
                        recordEntry(
                            mapKey: "\(sKey).\(deviceLabel)",
                            stableKey: sKey,
                            displayTitleHint: rawHint,
                            displayTitleOverride: titleOverride,
                            payload: payload,
                            role: role,
                            deviceLabel: deviceLabel,
                            deviceSymbol: deviceSymbol,
                            duration: duration,
                            pickups: appActivity.numberOfPickups,
                            isWebsite: false,
                            segmentStart: segStart
                        )
                    }

                    for await webActivity in categoryActivity.webDomains {
                        let duration = webActivity.totalActivityDuration
                        guard duration > 0 else { continue }
                        accountedCategoryDuration += duration

                        let domainName = webActivity.webDomain.domain?.trimmingCharacters(in: .whitespacesAndNewlines)
                        let resolvedDomain = (domainName?.isEmpty == false ? domainName! : nil) ?? "Website (\(deviceLabel))"
                        let webTitleOverride: String? = {
                            if let domainName, !domainName.isEmpty {
                                return domainName
                            }
                            if deviceSymbol != "iphone" {
                                return resolvedDomain
                            }
                            return nil
                        }()

                        let payload: ReportTokenPayload
                        let sKey: String
                        let roleOpt: ReportItemRole?

                        if let token = webActivity.webDomain.token {
                            payload = .webDomain(token)
                            sKey = cachedWebKey(token)
                            roleOpt = classify(
                                webToken: token,
                                stableKey: sKey,
                                categoryToken: catToken,
                                selections: selections
                            )
                        } else {
                            payload = .externalWeb(domain: resolvedDomain)
                            sKey = externalKey(prefix: "web", identifier: resolvedDomain)
                            roleOpt = classifyExternal(
                                stableKey: sKey,
                                categoryToken: catToken,
                                selections: selections
                            )
                        }

                        guard let role = roleOpt else { continue }
                        recordEntry(
                            mapKey: "\(sKey).\(deviceLabel)",
                            stableKey: sKey,
                            displayTitleHint: resolvedDomain,
                            displayTitleOverride: webTitleOverride,
                            payload: payload,
                            role: role,
                            deviceLabel: deviceLabel,
                            deviceSymbol: deviceSymbol,
                            duration: duration,
                            pickups: 0,
                            isWebsite: true,
                            segmentStart: segStart
                        )
                    }

                    let remainder = categoryActivity.totalActivityDuration - accountedCategoryDuration
                    if remainder >= 60 {
                        let fallbackTitle = (catName?.isEmpty == false ? catName! : "System Activity") + " (\(deviceLabel))"
                        let sKey = externalKey(prefix: "catrem", identifier: "\(fallbackTitle).\(deviceLabel)")
                        if let role = classifyExternal(stableKey: sKey, categoryToken: catToken, selections: selections) {
                            recordEntry(
                                mapKey: "\(sKey).\(deviceLabel)",
                                stableKey: sKey,
                                displayTitleHint: fallbackTitle,
                                payload: .externalApp(name: fallbackTitle, symbol: deviceSymbol),
                                role: role,
                                deviceLabel: deviceLabel,
                                deviceSymbol: deviceSymbol,
                                duration: remainder,
                                pickups: 0,
                                isWebsite: false,
                                segmentStart: segStart
                            )
                        }
                    }
                }
            }
        }

        let sortedRows = entriesByKey
            .map { key, value in
                ReportActivityRow(
                    id: key,
                    stableKey: value.stableKey,
                    displayTitleHint: value.displayTitleHint,
                    displayTitleOverride: value.displayTitleOverride,
                    payload: value.payload,
                    role: value.role,
                    deviceLabel: value.deviceLabel,
                    deviceSymbol: value.deviceSymbol,
                    durationSeconds: value.duration,
                    pickupsCount: value.pickups,
                    isWebsite: value.isWebsite,
                    hourlySeconds: value.hourlySeconds,
                    hourlySecondsByDayKey: value.hourlySecondsByDayKey,
                    dailySecondsByDayKey: value.dailySecondsByDayKey,
                    dailyPickupsByDayKey: value.dailyPickupsByDayKey,
                    workSplitPercent: value.workSplitPercent
                )
            }
            .sorted { $0.durationSeconds > $1.durationSeconds }

        let refDate = earliestSegmentDate ?? Date()
        let latestDate = latestSegmentDate ?? Date()

        return AggregationResult(
            referenceDate: refDate,
            latestSegmentDate: latestDate,
            observedDayKeys: observedDayKeySet.sorted(),
            workSeconds: workSeconds,
            relaxSeconds: relaxSeconds,
            unclassifiedSeconds: unclassifiedSeconds,
            hourlyWorkSeconds: hourlyWork,
            hourlyRelaxSeconds: hourlyRelax,
            deviceNames: observedDevices,
            rows: sortedRows
        )
    }

    static func parseStoredRole(_ raw: String) -> ReportItemRole? {
        if raw == "Untagged" || raw == "Tags" || raw == "Tag" || raw == "Other" || raw == "Unclassified" {
            return .unclassified
        }
        return ReportItemRole(rawValue: raw)
    }

    static func loadSavedSelections() -> SavedSelections {
        let groupDefaults = UserDefaults(suiteName: ScreenTimeSharedConstants.appGroupIdentifier)
        let decoder = PropertyListDecoder()

        let work = groupDefaults?.data(forKey: ScreenTimeSharedConstants.workSelectionKey)
            .flatMap { try? decoder.decode(FamilyActivitySelection.self, from: $0) }
            ?? FamilyActivitySelection()
        let relax = groupDefaults?.data(forKey: ScreenTimeSharedConstants.relaxSelectionKey)
            .flatMap { try? decoder.decode(FamilyActivitySelection.self, from: $0) }
            ?? FamilyActivitySelection()
        let excluded = groupDefaults?.data(forKey: ScreenTimeSharedConstants.excludedSelectionKey)
            .flatMap { try? decoder.decode(FamilyActivitySelection.self, from: $0) }
            ?? FamilyActivitySelection()

        var parsedOverrides: [String: ReportItemRole] = [:]
        for dict in [
            groupDefaults?.dictionary(forKey: ScreenTimeSharedConstants.roleOverridesKey),
            UserDefaults.standard.dictionary(forKey: ScreenTimeSharedConstants.roleOverridesKey)
        ].compactMap({ $0 }) {
            for (k, v) in dict {
                if let raw = v as? String, let role = parseStoredRole(raw) {
                    parsedOverrides[k] = role
                }
            }
        }

        return SavedSelections(work: work, relax: relax, excluded: excluded, overrides: parsedOverrides)
    }

    static func saveRoleOverride(payload: ReportTokenPayload, stableKey: String, to role: ReportItemRole) {
        var standardDict = (UserDefaults.standard.dictionary(forKey: ScreenTimeSharedConstants.roleOverridesKey) as? [String: String]) ?? [:]
        standardDict[stableKey] = role.rawValue
        UserDefaults.standard.set(standardDict, forKey: ScreenTimeSharedConstants.roleOverridesKey)

        if let groupDefaults = UserDefaults(suiteName: ScreenTimeSharedConstants.appGroupIdentifier) {
            var groupDict = (groupDefaults.dictionary(forKey: ScreenTimeSharedConstants.roleOverridesKey) as? [String: String]) ?? [:]
            groupDict[stableKey] = role.rawValue
            groupDefaults.set(groupDict, forKey: ScreenTimeSharedConstants.roleOverridesKey)
        }
    }

    static func classify(
        appToken: ApplicationToken,
        stableKey: String,
        categoryToken: ActivityCategoryToken?,
        selections: SavedSelections
    ) -> ReportItemRole? {
        if let explicitOverride = selections.overrides[stableKey] {
            return explicitOverride
        }
        if selections.excluded.applicationTokens.contains(appToken) { return nil }
        if let catToken = categoryToken, selections.excluded.categoryTokens.contains(catToken) {
            if selections.work.applicationTokens.contains(appToken) { return .work }
            if selections.relax.applicationTokens.contains(appToken) { return .relax }
            return nil
        }
        if selections.work.applicationTokens.contains(appToken) { return .work }
        if selections.relax.applicationTokens.contains(appToken) { return .relax }
        if let catToken = categoryToken {
            if selections.work.categoryTokens.contains(catToken) { return .work }
            if selections.relax.categoryTokens.contains(catToken) { return .relax }
        }
        return .unclassified
    }

    static func classify(
        webToken: WebDomainToken,
        stableKey: String,
        categoryToken: ActivityCategoryToken?,
        selections: SavedSelections
    ) -> ReportItemRole? {
        if let explicitOverride = selections.overrides[stableKey] {
            return explicitOverride
        }
        if selections.excluded.webDomainTokens.contains(webToken) { return nil }
        if selections.work.webDomainTokens.contains(webToken) { return .work }
        if selections.relax.webDomainTokens.contains(webToken) { return .relax }
        if let catToken = categoryToken {
            if selections.excluded.categoryTokens.contains(catToken) { return nil }
            if selections.work.categoryTokens.contains(catToken) { return .work }
            if selections.relax.categoryTokens.contains(catToken) { return .relax }
        }
        return .unclassified
    }

    static func classifyExternal(
        stableKey: String,
        categoryToken: ActivityCategoryToken?,
        selections: SavedSelections
    ) -> ReportItemRole? {
        if let explicitOverride = selections.overrides[stableKey] {
            return explicitOverride
        }
        if let catToken = categoryToken {
            if selections.excluded.categoryTokens.contains(catToken) { return nil }
            if selections.work.categoryTokens.contains(catToken) { return .work }
            if selections.relax.categoryTokens.contains(catToken) { return .relax }
        }
        return .unclassified
    }

    static func describeDevice(_ device: DeviceActivityData.Device) -> (String, String) {
        let modelLabel: String
        let symbol: String
        switch device.model {
        case .iPhone:
            modelLabel = "iPhone"
            symbol = "iphone"
        case .iPad:
            modelLabel = "iPad"
            symbol = "ipad"
        case .mac:
            modelLabel = "Mac"
            symbol = "laptopcomputer"
        case .iPod:
            modelLabel = "iPod"
            symbol = "ipodtouch"
        @unknown default:
            modelLabel = "Device"
            symbol = "apps.iphone"
        }

        if let explicitName = device.name?.trimmingCharacters(in: .whitespacesAndNewlines),
           !explicitName.isEmpty {
            return (explicitName, symbol)
        }
        return (modelLabel, symbol)
    }

    static func formatDuration(_ seconds: TimeInterval) -> String {
        let totalSeconds = Int(seconds.rounded())
        if totalSeconds <= 0 { return "0m" }
        if totalSeconds < 60 { return "<1m" }
        let minutes = totalSeconds / 60
        let hours = minutes / 60
        let rem = minutes % 60
        if hours == 0 { return "\(minutes)m" }
        if rem == 0 { return "\(hours)h" }
        return "\(hours)h \(rem)m"
    }

    static func formatMinutes(_ minutes: Int) -> String {
        let absMins = max(0, minutes)
        let hrs = absMins / 60
        let rem = absMins % 60
        if hrs == 0 { return "\(rem)m" }
        if rem == 0 { return "\(hrs)h" }
        return "\(hrs)h \(rem)m"
    }

    static func formatRatio(workSeconds: TimeInterval, relaxSeconds: TimeInterval) -> (display: String, numeric: Double?, explanation: String) {
        let wMins = Int((workSeconds / 60.0).rounded())
        let rMins = Int((relaxSeconds / 60.0).rounded())
        if wMins <= 0 && rMins <= 0 {
            return ("—", nil, "No activity across synced devices yet.")
        }
        if rMins <= 0 {
            return ("—", nil, "\(formatMinutes(wMins)) focused across devices · No relax time yet")
        }
        if wMins <= 0 {
            return ("0.0 : 1", 0.0, "\(formatMinutes(rMins)) relax across devices · No work time yet")
        }
        let ratio = Double(wMins) / Double(rMins)
        if ratio < 0.1 {
            return ("< 0.1 : 1", ratio, "Combined across all synced Screen Time devices")
        }
        return (String(format: "%.1f : 1", ratio), ratio, "Combined across all synced Screen Time devices")
    }

    @ViewBuilder
    static func tokenLabel(_ payload: ReportTokenPayload, titleOverride: String? = nil) -> some View {
        switch payload {
        case .app(let token):
            if let titleOverride, !titleOverride.isEmpty {
                HStack(spacing: 12) {
                    Label(token)
                        .labelStyle(.iconOnly)
                    Text(titleOverride)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(ReportBrandTheme.textPrimary)
                }
            } else {
                Label(token)
                    .labelStyle(.titleAndIcon)
            }
        case .webDomain(let token):
            if let titleOverride, !titleOverride.isEmpty {
                HStack(spacing: 12) {
                    Label(token)
                        .labelStyle(.iconOnly)
                    Text(titleOverride)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(ReportBrandTheme.textPrimary)
                }
            } else {
                Label(token)
                    .labelStyle(.titleAndIcon)
            }
        case .externalApp(let name, let symbol):
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(ReportBrandTheme.textSecondary)
                    .frame(width: 28, height: 28)
                Text(name)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(ReportBrandTheme.textPrimary)
            }
        case .externalWeb(let domain):
            HStack(spacing: 12) {
                Image(systemName: "globe")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(ReportBrandTheme.textSecondary)
                    .frame(width: 28, height: 28)
                Text(domain)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(ReportBrandTheme.textPrimary)
            }
        }
    }
}

// MARK: - Compact Non-Scrolling Native iOS 26 Liquid Glass Bottom Sheet (Matches image2.png)

struct AppRoleNativeBottomSheet: View {
    let row: ReportActivityRow
    let displayDurationSeconds: TimeInterval
    let currentRole: ReportItemRole
    let onSelectRole: (ReportItemRole) -> Void
    let onSplitChange: (Double?) -> Void

    @State private var selectedRole: ReportItemRole
    @State private var tab: SheetTab = .classify
    @State private var workPercent: Double
    @State private var lastHapticStep: Int = -1

    private enum SheetTab: String, CaseIterable, Identifiable {
        case classify = "Classify"
        case split = "Split Time"
        var id: String { rawValue }
    }

    init(
        row: ReportActivityRow,
        displayDurationSeconds: TimeInterval? = nil,
        currentRole: ReportItemRole,
        splitPercent: Double? = nil,
        tabBarClearance: CGFloat = AppRoleNativeBottomSheet.defaultTabBarClearance,
        onSelectRole: @escaping (ReportItemRole) -> Void,
        onSplitChange: @escaping (Double?) -> Void = { _ in }
    ) {
        self.row = row
        self.displayDurationSeconds = displayDurationSeconds ?? row.durationSeconds
        self.currentRole = currentRole
        self.tabBarClearance = tabBarClearance
        self.onSelectRole = onSelectRole
        self.onSplitChange = onSplitChange
        self._selectedRole = State(initialValue: currentRole)

        let fallback: Double
        switch currentRole {
        case .work: fallback = 100
        case .relax: fallback = 0
        case .unclassified: fallback = 50
        }
        self._workPercent = State(initialValue: min(100.0, max(0.0, splitPercent ?? fallback)))
    }

    private var totalMinutes: Int { Int((displayDurationSeconds / 60.0).rounded()) }
    private var workMinutes: Int { Int((Double(totalMinutes) * workPercent / 100.0).rounded()) }
    private var relaxMinutes: Int { max(0, totalMinutes - workMinutes) }

    /// Height of the transparent strip under the card. The floating tab bar is drawn
    /// over the sheet by the host app, so the sheet's own card stops above it.
    static let defaultTabBarClearance: CGFloat = 96

    /// Zero where the host draws no bar over the sheet: the card then reaches the
    /// bottom of the sheet and no empty strip shows.
    let tabBarClearance: CGFloat

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Mode", selection: $tab) {
                        ForEach(SheetTab.allCases) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                    .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                    .listRowBackground(Color.clear)
                }

                Section {
                    HStack(spacing: 12) {
                        ReportActivityAggregator.tokenLabel(row.payload, titleOverride: row.displayTitleOverride)
                            .lineLimit(1)

                        Spacer(minLength: 8)

                        Text(ReportActivityAggregator.formatDuration(displayDurationSeconds))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }

                    LabeledContent("Counts as") {
                        Text(selectedRole.rawValue)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(selectedRole.tintColor)
                    }
                }

                if tab == .classify {
                    Section {
                        ForEach(ReportItemRole.allCases) { option in
                            Button {
                                selectedRole = option
                                onSelectRole(option)
                                ReportHaptics.tick(.light)
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: option.symbolName)
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundStyle(option.tintColor)
                                        .frame(width: 26, height: 26)
                                        .background(
                                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                                .fill(option.tintColor.opacity(0.14))
                                        )

                                    Text(option.rawValue)
                                        .font(.body)
                                        .foregroundStyle(.primary)

                                    Spacer(minLength: 4)

                                    if option == selectedRole {
                                        Image(systemName: "checkmark")
                                            .font(.body.weight(.semibold))
                                            .foregroundStyle(.tint)
                                    }
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                } else {
                    Section {
                        VStack(alignment: .leading, spacing: 14) {
                            HStack(alignment: .firstTextBaseline) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("WORK")
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(ReportBrandTheme.workGreen)
                                    Text(ReportActivityAggregator.formatMinutes(workMinutes))
                                        .font(.title3.weight(.bold))
                                        .foregroundStyle(ReportBrandTheme.workGreen)
                                        .monospacedDigit()
                                }

                                Spacer()

                                VStack(alignment: .trailing, spacing: 2) {
                                    Text("RELAX")
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(ReportBrandTheme.alertRed)
                                    Text(ReportActivityAggregator.formatMinutes(relaxMinutes))
                                        .font(.title3.weight(.bold))
                                        .foregroundStyle(ReportBrandTheme.alertRed)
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
                                            ReportHaptics.tick(.light)
                                        }
                                    }
                                ),
                                in: 0...100,
                                step: 1,
                                onEditingChanged: { editing in
                                    if !editing {
                                        onSplitChange(workPercent)
                                        ReportHaptics.tick(.light)
                                    }
                                }
                            )
                            .tint(ReportBrandTheme.workGreen)
                            .accessibilityLabel("Work and relax split")
                            .accessibilityIdentifier("Work and relax split")
                            .accessibilityValue("\(Int(workPercent.rounded())) percent work")

                            Text("Slide to set how much of \(ReportActivityAggregator.formatDuration(displayDurationSeconds)) counts as work (left) or relax (right).")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 4)

                        HStack {
                            Button("Use app category") {
                                onSplitChange(nil)
                                switch selectedRole {
                                case .work: workPercent = 100
                                case .relax: workPercent = 0
                                case .unclassified: workPercent = 50
                                }
                                ReportHaptics.tick(.light)
                            }

                            Spacer()

                            Text("\(Int(workPercent.rounded()))% work")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .listSectionSpacing(.compact)
            .scrollBounceBehavior(.basedOnSize)
            .contentMargins(.top, 4, for: .scrollContent)
            .contentMargins(.bottom, tabBarClearance, for: .scrollContent)
            .navigationTitle(tab == .classify ? "Classify Activity" : "Split Time")
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.height((tab == .split ? 520 : 490) + tabBarClearance), .large])
        .presentationDragIndicator(.visible)
    }
}

// MARK: - Haptics inside the report extension

@MainActor
private enum ReportHaptics {
    private static let lightGenerator = UIImpactFeedbackGenerator(style: .light)
    private static let mediumGenerator = UIImpactFeedbackGenerator(style: .medium)
    private static let rigidGenerator = UIImpactFeedbackGenerator(style: .rigid)

    static func prepareAll() {
        lightGenerator.prepare()
        mediumGenerator.prepare()
        rigidGenerator.prepare()
    }

    static func tick(_ style: UIImpactFeedbackGenerator.FeedbackStyle, enabled: Bool = true) {
        guard enabled else { return }
        switch style {
        case .rigid:
            ReportHapticBridge.post(.detent)
            AudioServicesPlaySystemSound(1519)
            rigidGenerator.impactOccurred(intensity: 0.8)
            rigidGenerator.prepare()
        case .medium:
            ReportHapticBridge.post(.grab)
            AudioServicesPlaySystemSound(1520)
            mediumGenerator.impactOccurred()
            mediumGenerator.prepare()
        default:
            ReportHapticBridge.post(.release)
            AudioServicesPlaySystemSound(1519)
            lightGenerator.impactOccurred(intensity: 0.65)
            lightGenerator.prepare()
        }
    }
}

// MARK: - Daily Overview Unified Dashboard & View All Scene

struct DailyBalanceReportConfiguration {
    let isFullReport: Bool
    let anchorDate: Date
    let hostConfig: SharedHostConfigPayload
    let deviceNames: [String]
    /// Strip kept clear for the host's floating tab bar. Zero when the bar is
    /// docked at the top (iPad), so no bar sits over the sheet's bottom edge.
    let tabBarClearance: CGFloat
    let rows: [ReportActivityRow]
}

struct DailyBalanceReportScene: DeviceActivityReportScene {
    let context: DeviceActivityReport.Context
    let isFullReport: Bool
    /// No floating tab bar covers this report's sheet bottom, so the sheet
    /// runs to the bottom edge without an empty strip.
    var sheetIsFlushWithBottom: Bool = false
    let content: (DailyBalanceReportConfiguration) -> DailyBalanceReportView

    func makeConfiguration(
        representing data: DeviceActivityResults<DeviceActivityData>
    ) async -> DailyBalanceReportConfiguration {
        let result = await ReportActivityAggregator.collect(from: data)
        let hostConfig = SharedHostConfigBridge.load()
        return DailyBalanceReportConfiguration(
            isFullReport: isFullReport,
            anchorDate: result.latestSegmentDate,
            hostConfig: hostConfig,
            deviceNames: result.deviceNames,
            tabBarClearance: sheetIsFlushWithBottom ? 0 : AppRoleNativeBottomSheet.defaultTabBarClearance,
            rows: result.rows
        )
    }
}

struct DailyBalanceReportView: View {
    @Environment(\.colorScheme) private var colorScheme
    let configuration: DailyBalanceReportConfiguration

    @State private var navPath: [String] = []
    @State private var dayOffsetFromAnchor: Int = 0 // 0 = anchor day (Today), -1 = Yesterday, down to -6
    @State private var activeScope: ReportScopeFilter = .all
    @State private var selectedDeviceName: String? = nil
    @State private var roleOverrides: [String: ReportItemRole] = [:]
    @State private var splitOverrides: [String: Double] = [:]
    @State private var editingRow: ReportActivityRow? = nil

    private func workSplitPercent(for row: ReportActivityRow) -> Double? {
        splitOverrides[row.stableKey] ?? row.workSplitPercent
    }

    private var activeDate: Date {
        let cal = Calendar.current
        let base = cal.startOfDay(for: configuration.anchorDate)
        return cal.date(byAdding: .day, value: dayOffsetFromAnchor, to: base) ?? base
    }

    private var activeDayKey: String {
        ScreenTimeMonitorBridge.dayKey(for: activeDate)
    }

    private var dateBannerTitle: String {
        let cal = Calendar.current
        if cal.isDateInToday(activeDate) {
            let fmt = DateFormatter()
            fmt.dateFormat = "MMM d"
            return "Today, \(fmt.string(from: activeDate))"
        } else if cal.isDateInYesterday(activeDate) {
            return "Yesterday"
        } else {
            let fmt = DateFormatter()
            fmt.dateFormat = "EEEE, MMM d"
            return fmt.string(from: activeDate)
        }
    }

    private var dateBannerSubtitle: String {
        let fmt = DateFormatter()
        fmt.dateFormat = "MMM d, yyyy"
        let devLabel = configuration.deviceNames.count > 1 ? "All \(configuration.deviceNames.count) Devices" : "All Devices"
        return "\(fmt.string(from: activeDate)) · \(devLabel)"
    }

    private func effectiveRole(for row: ReportActivityRow) -> ReportItemRole {
        roleOverrides[row.stableKey] ?? row.role
    }

    private func dayDurationSeconds(for row: ReportActivityRow) -> TimeInterval {
        if configuration.isFullReport {
            return row.durationSeconds
        }
        return TimeInterval(row.dailySecondsByDayKey[activeDayKey] ?? 0)
    }

    private func dayPickups(for row: ReportActivityRow) -> Int {
        if configuration.isFullReport {
            return row.pickupsCount
        }
        return row.dailyPickupsByDayKey[activeDayKey] ?? 0
    }

    private var dayRows: [ReportActivityRow] {
        if configuration.isFullReport {
            return configuration.rows
        }
        return configuration.rows
            .filter { (dayDurationSeconds(for: $0)) > 0 }
            .sorted { dayDurationSeconds(for: $0) > dayDurationSeconds(for: $1) }
    }

    private var dayAdjustment: SharedDayAdjustment {
        configuration.hostConfig.adjustmentsByDayKey[activeDayKey] ?? SharedDayAdjustment()
    }

    private func splitEntry(
        for row: ReportActivityRow,
        seconds: Double,
        hourly: [Int] = []
    ) -> SplitSurfaceMath.Entry {
        SplitSurfaceMath.Entry(
            seconds: seconds,
            role: effectiveRole(for: row).splitRole,
            workSplitPercent: workSplitPercent(for: row),
            hourlySeconds: hourly
        )
    }

    private var dialTotals: (work: Double, relax: Double) {
        SplitSurfaceMath.dialTotals(
            dayRows.map { splitEntry(for: $0, seconds: dayDurationSeconds(for: $0)) },
            adjustmentWorkSeconds: Double(dayAdjustment.workSeconds),
            adjustmentRelaxSeconds: Double(dayAdjustment.relaxSeconds)
        )
    }

    private var totalWorkSeconds: TimeInterval { dialTotals.work }

    private var totalRelaxSeconds: TimeInterval { dialTotals.relax }

    private var totalOtherSeconds: TimeInterval {
        dayRows
            .filter { effectiveRole(for: $0) == .unclassified && workSplitPercent(for: $0) == nil }
            .reduce(0.0) { $0 + dayDurationSeconds(for: $1) }
    }

    private var hourlySplitSeconds: (work: [Int], relax: [Int]) {
        SplitSurfaceMath.hourlyBars(
            dayRows.map {
                splitEntry(for: $0, seconds: 0, hourly: $0.hourlySecondsByDayKey[activeDayKey] ?? [])
            }
        )
    }

    private var hourlyWorkMinutes: [Int] {
        hourlySplitSeconds.work.map { Int((Double($0) / 60.0).rounded()) }
    }

    private var hourlyRelaxMinutes: [Int] {
        hourlySplitSeconds.relax.map { Int((Double($0) / 60.0).rounded()) }
    }

    private var deviceFilteredRows: [ReportActivityRow] {
        guard let selectedDeviceName else {
            return dayRows
        }
        return dayRows.filter { $0.deviceLabel == selectedDeviceName }
    }

    private var filteredRows: [ReportActivityRow] {
        let base = deviceFilteredRows
        guard let targetRole = activeScope.role else {
            return base
        }
        return base.filter { effectiveRole(for: $0) == targetRole }
    }

    var body: some View {
        Group {
            if configuration.isFullReport {
                standaloneFullReportBody
            } else {
                NavigationStack(path: $navPath) {
                    unifiedOverviewScrollDashboard
                        .toolbar(.hidden, for: .navigationBar)
                        .navigationDestination(for: String.self) { route in
                            if route == "all" {
                                pushedFullReportDestination
                                    .toolbar(.hidden, for: .navigationBar)
                                    .background(ReportInteractivePopEnabler())
                            }
                        }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(ReportBrandTheme.canvasMidnight.ignoresSafeArea())
        .onChange(of: navPath.isEmpty) { _, isEmpty in
            ReportSubpageBridge.post(pushed: !isEmpty)
        }
        .onDisappear {
            ReportSubpageBridge.post(pushed: false)
        }
        .dismissReportSheetWhenRequested(editingRow: $editingRow)
        .sheet(item: $editingRow) { row in
            AppRoleNativeBottomSheet(
                row: row,
                displayDurationSeconds: dayDurationSeconds(for: row),
                currentRole: effectiveRole(for: row),
                splitPercent: workSplitPercent(for: row),
                tabBarClearance: configuration.tabBarClearance,
                onSelectRole: { chosen in
                    roleOverrides[row.stableKey] = chosen
                    ReportActivityAggregator.saveRoleOverride(
                        payload: row.payload,
                        stableKey: row.stableKey,
                        to: chosen
                    )
                },
                onSplitChange: { percent in
                    if let percent {
                        splitOverrides[row.stableKey] = percent
                    } else {
                        splitOverrides.removeValue(forKey: row.stableKey)
                    }
                    SharedHostConfigBridge.setAppWorkSplit(
                        stableKey: row.stableKey,
                        workPercent: percent
                    )
                }
            )
        }
    }

    // MARK: - Unified Multi-Device Overview ScrollView
    private var unifiedOverviewScrollDashboard: some View {
        let previewRows = Array(dayRows.prefix(5))
        let workMins = Int((totalWorkSeconds / 60.0).rounded())
        let relaxMins = Int((totalRelaxSeconds / 60.0).rounded())

        return ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                // Editorial Display Title (Scrolls cleanly & disappears when "View All" is opened!)
                Text("Overview")
                    .font(ReportBrandTheme.displayFont(size: 34, weight: .bold))
                    .foregroundStyle(ReportBrandTheme.textPrimary)
                    .padding(.top, 4)

                // 1. Multi-Device Interactive Circular Ratio Dial Card
                ReportDailyRatioDialCard(
                    workMinutes: workMins,
                    relaxMinutes: relaxMins,
                    deviceCount: max(1, configuration.deviceNames.count),
                    hapticsEnabled: configuration.hostConfig.hapticsEnabled ?? true
                )

                // 2. Date Selector Row with < and > Buttons (Disappears cleanly when "View All" is opened!)
                dateStepperRow

                // 3. Multi-Device 24-Hour Activity Rhythm Card
                ReportActivityRhythmCard(
                    workMinutes: workMins,
                    relaxMinutes: relaxMins,
                    hourlyWorkMinutes: hourlyWorkMinutes,
                    hourlyRelaxMinutes: hourlyRelaxMinutes,
                    referenceDate: activeDate,
                    deviceNames: configuration.deviceNames,
                    activeGoals: configuration.hostConfig.activeGoals
                )

                // 4. Seamless Live Screen Time Report Section
                VStack(alignment: .leading, spacing: 14) {
                    Rectangle()
                        .fill(ReportBrandTheme.divider)
                        .frame(height: 0.5)

                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.shield.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(ReportBrandTheme.workGreen)
                        Text("Live Screen Time Report")
                            .font(ReportBrandTheme.displayFont(size: 16, weight: .bold))
                            .foregroundStyle(ReportBrandTheme.textPrimary)

                        Spacer()

                        Button {
                            navPath.append("all")
                        } label: {
                            HStack(spacing: 4) {
                                Text("View All")
                                    .font(ReportBrandTheme.captionFont(size: 11, weight: .semibold))
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 9, weight: .bold))
                            }
                            .foregroundStyle(ReportBrandTheme.accentBlue)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(ReportBrandTheme.accentBlue.opacity(0.14)))
                        }
                        .buttonStyle(.plain)
                    }

                    totalsStripHeader(
                        workSec: totalWorkSeconds,
                        relaxSec: totalRelaxSeconds,
                        otherSec: totalOtherSeconds
                    )

                    if !configuration.deviceNames.isEmpty {
                        compactDeviceTags
                    }

                    Rectangle()
                        .fill(ReportBrandTheme.divider)
                        .frame(height: 0.5)

                    if previewRows.isEmpty {
                        emptyStateView
                    } else {
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(Array(previewRows.enumerated()), id: \.element.id) { index, row in
                                Button {
                                    editingRow = row
                                } label: {
                                    VStack(spacing: 0) {
                                        reportRowView(row, showPickups: false)
                                            .padding(.vertical, 10)
                                            .contentShape(Rectangle())

                                        if index < previewRows.count - 1 {
                                            Rectangle()
                                                .fill(ReportBrandTheme.divider)
                                                .frame(height: 0.5)
                                        }
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(.top, 4)

                Spacer(minLength: 112)
            }
            .padding(.horizontal, ReportBrandTheme.screenGutter)
            .padding(.top, 4)
        }
        // Keep the last totals row clear of the app's floating tab bar.
        .contentMargins(.bottom, 104, for: .scrollContent)
        .background(ReportBrandTheme.canvasMidnight.ignoresSafeArea())
    }

    private var dateStepperRow: some View {
        let canGoBack = dayOffsetFromAnchor > -6
        let canGoForward = dayOffsetFromAnchor < 0

        return HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(dateBannerTitle)
                    .font(ReportBrandTheme.displayFont(size: 22, weight: .bold))
                    .foregroundStyle(ReportBrandTheme.textPrimary)

                Text(dateBannerSubtitle)
                    .font(ReportBrandTheme.captionFont(size: 13, weight: .regular))
                    .foregroundStyle(ReportBrandTheme.textSecondary)
            }

            Spacer()

            HStack(spacing: 2) {
                Button {
                    if canGoBack {
                        dayOffsetFromAnchor -= 1
                    }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(canGoBack ? ReportBrandTheme.textPrimary : ReportBrandTheme.textSecondary.opacity(0.35))
                        .frame(width: 36, height: 34)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!canGoBack)

                Button {
                    if canGoForward {
                        dayOffsetFromAnchor += 1
                    }
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(canGoForward ? ReportBrandTheme.textPrimary : ReportBrandTheme.textSecondary.opacity(0.35))
                        .frame(width: 36, height: 34)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!canGoForward)
            }
            .padding(3)
            .background(Capsule().fill(ReportBrandTheme.raisedSurface))
            .overlay(Capsule().strokeBorder(ReportBrandTheme.cardBorder, lineWidth: 0.5))
        }
        .padding(.horizontal, 2)
    }

    // MARK: - Instant 0ms Pushed "View All" Page (No Overview Title, No < > Arrows!)
    private var pushedFullReportDestination: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                Button {
                    if !navPath.isEmpty {
                        navPath.removeLast()
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 15, weight: .semibold))
                        Text("Back")
                            .font(ReportBrandTheme.captionFont(size: 15, weight: .semibold))
                    }
                    .foregroundStyle(ReportBrandTheme.accentBlue)
                    .padding(.vertical, 6)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Spacer()

                Text("All Screen Time")
                    .font(ReportBrandTheme.displayFont(size: 17, weight: .bold))
                    .foregroundStyle(ReportBrandTheme.textPrimary)

                Spacer()

                Color.clear.frame(width: 52, height: 1)
            }
            .padding(.horizontal, ReportBrandTheme.screenGutter)
            .padding(.top, 4)
            .padding(.bottom, 10)
            .background(ReportBrandTheme.canvasMidnight)

            Rectangle()
                .fill(ReportBrandTheme.divider)
                .frame(height: 0.5)

            standaloneFullReportBody
        }
        .background(ReportBrandTheme.canvasMidnight.ignoresSafeArea())
        .simultaneousGesture(
            DragGesture(minimumDistance: 18, coordinateSpace: .local)
                .onEnded { value in
                    if value.startLocation.x < 32 && value.translation.width > 55 && abs(value.translation.height) < 70 {
                        if !navPath.isEmpty {
                            navPath.removeLast()
                        }
                    }
                }
        )
    }

    private var standaloneFullReportBody: some View {
        let activeRows = deviceFilteredRows
        let adj = selectedDeviceName == nil ? dayAdjustment : SharedDayAdjustment()
        let splitTotals = SplitSurfaceMath.dialTotals(
            activeRows.map { splitEntry(for: $0, seconds: dayDurationSeconds(for: $0)) },
            adjustmentWorkSeconds: Double(adj.workSeconds),
            adjustmentRelaxSeconds: Double(adj.relaxSeconds)
        )
        let workSec = splitTotals.work
        let relaxSec = splitTotals.relax
        let otherSec = activeRows
            .filter { effectiveRole(for: $0) == .unclassified && workSplitPercent(for: $0) == nil }
            .reduce(0.0) { $0 + dayDurationSeconds(for: $1) }

        return VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                totalsStripHeader(workSec: workSec, relaxSec: relaxSec, otherSec: otherSec)

                if !configuration.deviceNames.isEmpty {
                    fullReportDeviceStrip
                }

                if !dayRows.isEmpty {
                    fullReportFilterBar
                }
            }
            .padding(.horizontal, ReportBrandTheme.screenGutter)
            .padding(.top, 14)
            .padding(.bottom, 12)
            .background(ReportBrandTheme.canvasMidnight)

            Rectangle()
                .fill(ReportBrandTheme.divider)
                .frame(height: 0.5)

            if filteredRows.isEmpty {
                emptyStateView
                    .padding(.horizontal, ReportBrandTheme.screenGutter)
                    .padding(.top, 20)
                Spacer(minLength: 0)
            } else {
                List {
                    ForEach(Array(filteredRows.enumerated()), id: \.element.id) { index, row in
                        Button {
                            editingRow = row
                        } label: {
                            VStack(spacing: 0) {
                                reportRowView(row, showPickups: true)
                                    .padding(.vertical, 10)
                                    .contentShape(Rectangle())

                                if index < filteredRows.count - 1 {
                                    Rectangle()
                                        .fill(ReportBrandTheme.divider)
                                        .frame(height: 0.5)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        .listRowInsets(EdgeInsets(
                            top: index == 0 ? 8 : 0,
                            leading: ReportBrandTheme.screenGutter,
                            bottom: index == filteredRows.count - 1 ? 12 : 0,
                            trailing: ReportBrandTheme.screenGutter
                        ))
                        .listRowSeparator(.hidden)
                        .listRowBackground(ReportBrandTheme.canvasMidnight)
                    }

                    if configuration.deviceNames.count <= 1 {
                        Text("To include MacBook Air or other Apple devices on this iCloud account, enable Screen Time → Share Across Devices on each device.")
                            .font(ReportBrandTheme.captionFont(size: 12, weight: .regular))
                            .foregroundStyle(ReportBrandTheme.textSecondary)
                            .listRowInsets(EdgeInsets(
                                top: 8,
                                leading: ReportBrandTheme.screenGutter,
                                bottom: 112,
                                trailing: ReportBrandTheme.screenGutter
                            ))
                            .listRowSeparator(.hidden)
                            .listRowBackground(ReportBrandTheme.canvasMidnight)
                    } else {
                        Color.clear
                            .frame(height: 96)
                            .listRowInsets(EdgeInsets())
                            .listRowSeparator(.hidden)
                            .listRowBackground(ReportBrandTheme.canvasMidnight)
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var emptyStateView: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(dayRows.isEmpty
                 ? "No Screen Time usage recorded for this date yet"
                 : "No items under \(activeScope.rawValue)")
                .font(ReportBrandTheme.displayFont(size: 15, weight: .semibold))
                .foregroundStyle(ReportBrandTheme.textPrimary)
            Text("Use any app or website on your iPhone, iPad, or Mac to populate live Screen Time metrics.")
                .font(ReportBrandTheme.captionFont(size: 12, weight: .regular))
                .foregroundStyle(ReportBrandTheme.textSecondary)
        }
        .padding(.vertical, 8)
    }

    private var compactDeviceTags: some View {
        HStack(spacing: 6) {
            ForEach(Array(configuration.deviceNames.prefix(4)), id: \.self) { name in
                Text(name)
                    .font(ReportBrandTheme.telemetryFont(size: 10, weight: .medium))
                    .foregroundStyle(ReportBrandTheme.textSecondary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(ReportBrandTheme.surfaceGraphite))
                    .lineLimit(1)
            }
        }
    }

    private var fullReportDeviceStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                deviceChip(title: "All Devices", isSelected: selectedDeviceName == nil) {
                    selectedDeviceName = nil
                }

                ForEach(configuration.deviceNames, id: \.self) { name in
                    let isSelected = (selectedDeviceName == name)
                    deviceChip(title: name, isSelected: isSelected) {
                        selectedDeviceName = isSelected ? nil : name
                    }
                }
            }
        }
    }

    private func deviceChip(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(ReportBrandTheme.telemetryFont(size: 10, weight: isSelected ? .bold : .medium))
                .foregroundStyle(isSelected ? Color.white : ReportBrandTheme.textSecondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(
                    Capsule().fill(isSelected ? ReportBrandTheme.accentBlue : ReportBrandTheme.surfaceGraphite)
                )
        }
        .buttonStyle(.plain)
    }

    private func totalsStripHeader(workSec: TimeInterval, relaxSec: TimeInterval, otherSec: TimeInterval) -> some View {
        let totalSec = max(1.0, workSec + relaxSec + otherSec)

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                durationMetricColumn(
                    label: "WORK",
                    value: ReportActivityAggregator.formatDuration(workSec),
                    color: ReportBrandTheme.workGreen
                )
                durationMetricColumn(
                    label: "RELAX",
                    value: ReportActivityAggregator.formatDuration(relaxSec),
                    color: ReportBrandTheme.alertRed
                )
                durationMetricColumn(
                    label: "OTHER",
                    value: ReportActivityAggregator.formatDuration(otherSec),
                    color: ReportBrandTheme.textSecondary
                )
            }
            .padding(.top, 2)
            .fixedSize(horizontal: false, vertical: true)

            GeometryReader { geo in
                let width = geo.size.width
                let wFrac = workSec / totalSec
                let rFrac = relaxSec / totalSec
                let oFrac = otherSec / totalSec
                HStack(spacing: 2) {
                    if workSec > 0 {
                        Capsule().fill(ReportBrandTheme.workGreen).frame(width: max(3, width * wFrac - 2))
                    }
                    if relaxSec > 0 {
                        Capsule().fill(ReportBrandTheme.alertRed).frame(width: max(3, width * rFrac - 2))
                    }
                    if otherSec > 0 {
                        Capsule().fill(ReportBrandTheme.textMuted).frame(width: max(3, width * oFrac))
                    }
                }
            }
            .frame(height: 4)
            .background(Capsule().fill(ReportBrandTheme.surfaceGraphite))
        }
    }

    private func durationMetricColumn(label: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(ReportBrandTheme.telemetryFont(size: 10, weight: .bold))
                .tracking(0.8)
                .foregroundStyle(ReportBrandTheme.textSecondary)
                .lineLimit(1)
            Text(value)
                .font(ReportBrandTheme.roundedMetricFont(size: 22, weight: .bold))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var fullReportFilterBar: some View {
        let base = deviceFilteredRows
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(ReportScopeFilter.allCases) { scope in
                    let isSelected = activeScope == scope
                    let count: Int = {
                        guard let role = scope.role else { return base.count }
                        return base.filter { effectiveRole(for: $0) == role }.count
                    }()
                    let foreground: Color = {
                        guard isSelected else { return ReportBrandTheme.textSecondary }
                        return (scope == .work && colorScheme == .dark) ? .black : .white
                    }()

                    Button {
                        activeScope = scope
                    } label: {
                        Text("\(scope.rawValue) (\(count))")
                            .font(ReportBrandTheme.captionFont(size: 12, weight: isSelected ? .bold : .medium))
                            .foregroundStyle(foreground)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(
                                Capsule().fill(isSelected ? scopeTint(scope) : ReportBrandTheme.surfaceGraphite)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func scopeTint(_ scope: ReportScopeFilter) -> Color {
        switch scope {
        case .all: return ReportBrandTheme.accentBlue
        case .work: return ReportBrandTheme.workGreen
        case .relax: return ReportBrandTheme.alertRed
        case .other: return ReportBrandTheme.textSecondary
        }
    }

    private func reportRowView(_ row: ReportActivityRow, showPickups: Bool) -> some View {
        let role = effectiveRole(for: row)
        let rowSeconds = dayDurationSeconds(for: row)
        let pickups = dayPickups(for: row)

        return HStack(alignment: .center, spacing: 10) {
            ReportActivityAggregator.tokenLabel(row.payload, titleOverride: row.displayTitleOverride)
                .foregroundStyle(ReportBrandTheme.textPrimary)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 6) {
                if showPickups && pickups > 0 {
                    Text("\(pickups)x")
                        .font(ReportBrandTheme.telemetryFont(size: 10, weight: .medium))
                        .foregroundStyle(ReportBrandTheme.textSecondary)
                }

                Image(systemName: row.deviceSymbol)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(ReportBrandTheme.textSecondary)

                Text(role.rawValue.uppercased())
                    .font(ReportBrandTheme.telemetryFont(size: 9, weight: .bold))
                    .foregroundStyle(role.badgeColor)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(role.badgeColor.opacity(0.14), in: Capsule())

                Text(ReportActivityAggregator.formatDuration(rowSeconds))
                    .font(ReportBrandTheme.roundedMetricFont(size: 15, weight: .bold))
                    .foregroundStyle(ReportBrandTheme.textPrimary)
                    .frame(minWidth: 42, alignment: .trailing)
            }
        }
    }
}

// MARK: - Multi-Device Interactive Circular Ratio Dial Card

struct ReportDailyRatioDialCard: View {
    @Environment(\.colorScheme) private var colorScheme
    let workMinutes: Int
    let relaxMinutes: Int
    let deviceCount: Int
    var hapticsEnabled: Bool = true

    @State private var isScrubbing: Bool = false
    @State private var scrubAngleDegrees: Double = 0.0
    @State private var lastTouchAngle: Double? = nil
    @State private var lastHapticDetent: Int = 0
    @State private var hapticGrabTick: Int = 0
    @State private var hapticDetentTick: Int = 0
    @State private var hapticReleaseTick: Int = 0

    private func naturalDegrees() -> Double {
        let total = workMinutes + relaxMinutes
        guard total > 0 else { return 0.0 }
        if workMinutes >= relaxMinutes {
            let ratio = Double(workMinutes) / Double(max(1, relaxMinutes))
            return min(330.0, max(0.0, (ratio - 1.0) * 80.0))
        } else {
            let decimalRatio = Double(workMinutes) / Double(max(1, relaxMinutes))
            return -min(300.0, max(0.0, (1.0 - decimalRatio) * 300.0))
        }
    }

    private var currentAngleDegrees: Double {
        isScrubbing ? scrubAngleDegrees : naturalDegrees()
    }

    private var ratioDisplayString: String {
        if isScrubbing {
            if scrubAngleDegrees >= 0 {
                let simRatio = 1.0 + (scrubAngleDegrees / 80.0)
                return String(format: "%.1f : 1", simRatio)
            } else {
                let decimalRatio = max(0.0, 1.0 - (abs(scrubAngleDegrees) / 300.0))
                return decimalRatio < 0.05 ? "< 0.1 : 1" : String(format: "%.1f : 1", decimalRatio)
            }
        }
        return ReportActivityAggregator.formatRatio(
            workSeconds: TimeInterval(workMinutes * 60),
            relaxSeconds: TimeInterval(relaxMinutes * 60)
        ).display
    }

    private var statusBadge: (text: String, color: Color) {
        // No data must never read as a 1:1 day.
        if workMinutes + relaxMinutes <= 0 {
            return ("NO ACTIVITY YET", ReportBrandTheme.textSecondary)
        }
        if relaxMinutes <= 0 {
            return ("NO RELAX TIME YET", ReportBrandTheme.textSecondary)
        }
        if workMinutes <= 0 {
            return ("NO WORK TIME YET", ReportBrandTheme.textSecondary)
        }
        let angle = currentAngleDegrees
        let isWork = angle >= 0
        let color = isWork ? ReportBrandTheme.workGreen : ReportBrandTheme.alertRed
        if isScrubbing {
            return (isWork ? "WORK DOMINANT (+)" : "RELAX DOMINANT (−)", color)
        }
        if abs(angle) < 2.0 {
            return ("EVEN SPLIT", ReportBrandTheme.textPrimary.opacity(0.8))
        }
        return (isWork ? "WORK LEADS" : "RELAX LEADS", color)
    }

    private var simulatedDurations: (work: Int, relax: Int) {
        if isScrubbing {
            let baseTotal = max(60, workMinutes + relaxMinutes)
            let r: Double = scrubAngleDegrees >= 0
                ? (1.0 + scrubAngleDegrees / 80.0)
                : max(0.05, 1.0 - abs(scrubAngleDegrees) / 300.0)
            let wFrac = r / (r + 1.0)
            let rFrac = 1.0 / (r + 1.0)
            return (Int((Double(baseTotal) * wFrac).rounded()), Int((Double(baseTotal) * rFrac).rounded()))
        }
        return (workMinutes, relaxMinutes)
    }

    /// The small handle on the ring can be dragged around the circle in both directions.
    private func pipTouchAngle(_ point: CGPoint, in center: CGPoint) -> Double {
        atan2(point.y - center.y, point.x - center.x) * 180.0 / Double.pi
    }

    var body: some View {
        let currentDeg = currentAngleDegrees
        let absDeg = abs(currentDeg)
        let isWork = currentDeg >= 0
        let activeColor = isWork ? ReportBrandTheme.workGreen : ReportBrandTheme.alertRed
        let sweepFrac = min(0.95, max(0.015, absDeg / 360.0))
        let radius: CGFloat = 86
        let badge = statusBadge
        let durations = simulatedDurations

        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                Text("Daily Ratio")
                    .font(ReportBrandTheme.captionFont(size: 14, weight: .medium))
                    .foregroundStyle(ReportBrandTheme.textSecondary)

                Spacer()

                HStack(spacing: 4) {
                    Image(systemName: workMinutes + relaxMinutes > 0
                          ? (workMinutes >= relaxMinutes ? "arrow.up.right" : "arrow.down.right")
                          : "clock")
                        .font(.system(size: 11, weight: .bold))
                    Text(workMinutes + relaxMinutes > 0
                         ? (deviceCount > 1 ? "All \(deviceCount) Devices" : "Active Today")
                         : "Awaiting Activity")
                        .font(ReportBrandTheme.captionFont(size: 13, weight: .semibold))
                }
                .foregroundStyle(workMinutes + relaxMinutes > 0
                                 ? (workMinutes >= relaxMinutes ? ReportBrandTheme.workGreen : ReportBrandTheme.alertRed)
                                 : ReportBrandTheme.textSecondary)
            }

            GeometryReader { geo in
                let dialCenter = CGPoint(x: geo.size.width / 2.0, y: geo.size.height / 2.0)

                ZStack {
                    Circle()
                        .stroke(ReportBrandTheme.divider, style: StrokeStyle(lineWidth: 5, dash: [2, 6]))
                        .frame(width: 196, height: 196)

                    Capsule()
                        .fill(ReportBrandTheme.textPrimary.opacity(0.45))
                        .frame(width: 3, height: 9)
                        .offset(y: -86)

                    Circle()
                        .stroke(
                            colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.07),
                            style: StrokeStyle(lineWidth: 12, lineCap: .round)
                        )
                        .frame(width: 172, height: 172)

                    if absDeg > 1.0 {
                        if isWork {
                            Circle()
                                .trim(from: 0, to: CGFloat(sweepFrac))
                                .stroke(ReportBrandTheme.workGreen, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                                .frame(width: 172, height: 172)
                        } else {
                            Circle()
                                .trim(from: 0, to: CGFloat(sweepFrac))
                                .stroke(ReportBrandTheme.alertRed, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                                .scaleEffect(x: -1, y: 1)
                                .frame(width: 172, height: 172)
                        }
                    }

                    let scrubGesture = DragGesture(minimumDistance: 0, coordinateSpace: .named("ratioDial"))
                        .onChanged { val in
                            let touch = pipTouchAngle(val.location, in: dialCenter)
                            if !isScrubbing {
                                isScrubbing = true
                                scrubAngleDegrees = naturalDegrees()
                                lastTouchAngle = touch
                                lastHapticDetent = Int(floor(scrubAngleDegrees / 10.0))
                                ReportHaptics.prepareAll()
                                ReportHaptics.tick(.medium, enabled: hapticsEnabled)
                                hapticGrabTick &+= 1
                                return
                            }
                            guard let last = lastTouchAngle else {
                                lastTouchAngle = touch
                                return
                            }
                            var delta = touch - last
                            if delta > 180 { delta -= 360 } else if delta < -180 { delta += 360 }
                            lastTouchAngle = touch

                            let newAngle = min(330.0, max(-300.0, scrubAngleDegrees + delta))
                            scrubAngleDegrees = newAngle
                            let detent = Int(floor(newAngle / 10.0))
                            if detent != lastHapticDetent {
                                lastHapticDetent = detent
                                ReportHaptics.tick(.rigid, enabled: hapticsEnabled)
                                hapticDetentTick &+= 1
                            }
                        }
                        .onEnded { _ in
                            guard isScrubbing else { return }
                            ReportHaptics.tick(.light, enabled: hapticsEnabled)
                            hapticReleaseTick &+= 1
                            lastTouchAngle = nil
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.78)) {
                                scrubAngleDegrees = naturalDegrees()
                                isScrubbing = false
                            }
                        }

                    // Ring-wide scrub band so dragging anywhere on the dial ring triggers scrubbing & haptics.
                    Circle()
                        .stroke(Color.white.opacity(0.001), lineWidth: 44)
                        .frame(width: 172, height: 172)
                        .contentShape(Circle().stroke(lineWidth: 44))
                        .highPriorityGesture(scrubGesture)

                    let pipAngleDeg = isWork ? (-90.0 + currentDeg) : (-90.0 - absDeg)
                    let rad = pipAngleDeg * .pi / 180.0
                    ZStack {
                        Circle()
                            .fill(Color.white.opacity(0.001))
                            .frame(width: 56, height: 56)
                        Circle()
                            .fill(Color.white)
                            .overlay(Circle().strokeBorder(activeColor, lineWidth: 2))
                            .frame(width: 16, height: 16)
                    }
                    .contentShape(Circle())
                    .offset(x: radius * CGFloat(cos(rad)), y: radius * CGFloat(sin(rad)))
                    .highPriorityGesture(scrubGesture)
                    .accessibilityElement()
                    .accessibilityLabel("Ratio handle. Drag around the ring to preview the ratio")
                    .accessibilityValue(ratioDisplayString)

                    VStack(spacing: 4) {
                        Text(ratioDisplayString)
                            .font(ReportBrandTheme.roundedMetricFont(size: 44, weight: .heavy))
                            .foregroundStyle(ReportBrandTheme.textPrimary)
                            .lineLimit(1)

                        Text(badge.text)
                            .font(ReportBrandTheme.displayFont(size: 10, weight: .bold))
                            .tracking(1.0)
                            .foregroundStyle(badge.color)
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .coordinateSpace(name: "ratioDial")
            }
            .frame(maxWidth: .infinity)
            .frame(height: 204)

            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Work Time")
                        .font(ReportBrandTheme.captionFont(size: 12, weight: .medium))
                        .foregroundStyle(ReportBrandTheme.textSecondary)
                    Text(ReportActivityAggregator.formatMinutes(durations.work))
                        .font(ReportBrandTheme.roundedMetricFont(size: 17, weight: .bold))
                        .foregroundStyle(isWork ? ReportBrandTheme.workGreen : ReportBrandTheme.textPrimary)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 3) {
                    Text("Relax Time")
                        .font(ReportBrandTheme.captionFont(size: 12, weight: .medium))
                        .foregroundStyle(ReportBrandTheme.textSecondary)
                    Text(ReportActivityAggregator.formatMinutes(durations.relax))
                        .font(ReportBrandTheme.roundedMetricFont(size: 17, weight: .bold))
                        .foregroundStyle(!isWork ? ReportBrandTheme.alertRed : ReportBrandTheme.textPrimary)
                }
            }
            .padding(.top, 4)
            .overlay(alignment: .top) {
                Rectangle().fill(ReportBrandTheme.divider).frame(height: 0.5)
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(ReportBrandTheme.surfaceGraphite)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .strokeBorder(ReportBrandTheme.cardBorder, lineWidth: 0.5)
        )
        .sensoryFeedback(.impact(weight: .medium), trigger: hapticGrabTick) { _, _ in hapticsEnabled }
        .sensoryFeedback(.impact(flexibility: .rigid, intensity: 0.8), trigger: hapticDetentTick) { _, _ in hapticsEnabled }
        .sensoryFeedback(.impact(weight: .light), trigger: hapticReleaseTick) { _, _ in hapticsEnabled }
    }
}

// MARK: - Multi-Device 24-Hour Activity Rhythm Card

struct ReportActivityRhythmCard: View {
    let workMinutes: Int
    let relaxMinutes: Int
    let hourlyWorkMinutes: [Int]
    let hourlyRelaxMinutes: [Int]
    let referenceDate: Date
    let deviceNames: [String]
    let activeGoals: [SharedGoalConfig]

    @State private var scrubbedHourIndex: Int? = nil

    private var totalMinutes: Int { workMinutes + relaxMinutes }

    private var ratioString: String {
        ReportActivityAggregator.formatRatio(
            workSeconds: TimeInterval(workMinutes * 60),
            relaxSeconds: TimeInterval(relaxMinutes * 60)
        ).display
    }

    private var targetStatus: (text: String, isMet: Bool) {
        if let workGoal = activeGoals.first(where: { $0.typeRaw == "dailyWorkTarget" }) {
            let rem = max(0, workGoal.targetMinutes - workMinutes)
            if rem == 0 && workMinutes > 0 {
                return ("Target Met", true)
            }
            return (ReportActivityAggregator.formatMinutes(rem), false)
        }
        if let relaxGoal = activeGoals.first(where: { $0.typeRaw == "dailyRelaxCeiling" }) {
            if relaxMinutes > relaxGoal.targetMinutes {
                return ("Off Track", false)
            }
            let rem = max(0, relaxGoal.targetMinutes - relaxMinutes)
            return (ReportActivityAggregator.formatMinutes(rem), relaxMinutes > 0)
        }
        if let ratioGoal = activeGoals.first(where: { $0.typeRaw == "workToRelaxRatioRange" }) {
            guard workMinutes + relaxMinutes > 0 else { return ("Pending", false) }
            if relaxMinutes == 0 { return ("Target Met", true) }
            let r = Double(workMinutes) / Double(relaxMinutes)
            return (r >= ratioGoal.minRatio && r <= ratioGoal.maxRatio)
                ? ("Target Met", true)
                : ("Off Track", false)
        }
        return ("--", false)
    }

    private func totalsRow(target: (text: String, isMet: Bool)) -> some View {
        HStack {
            subMetricCell(
                label: "Selected Day",
                value: ReportActivityAggregator.formatMinutes(totalMinutes),
                color: ReportBrandTheme.textPrimary
            )
            Spacer()
            subMetricCell(
                label: "Work",
                value: ReportActivityAggregator.formatMinutes(workMinutes),
                color: ReportBrandTheme.workGreen
            )
            Spacer()
            subMetricCell(
                label: "Relax",
                value: ReportActivityAggregator.formatMinutes(relaxMinutes),
                color: ReportBrandTheme.alertRed
            )
            Spacer()
            subMetricCell(
                label: "Target Left",
                value: target.text,
                color: target.isMet ? ReportBrandTheme.workGreen : ReportBrandTheme.textSecondary
            )
        }
        .padding(.top, 6)
        .overlay(alignment: .top) {
            Rectangle().fill(ReportBrandTheme.divider).frame(height: 0.5)
        }
    }

    var body: some View {
        let maxTracked = max(
            15,
            (0..<24).map { hourlyWorkMinutes[$0] + hourlyRelaxMinutes[$0] }.max() ?? 60
        )
        let target = targetStatus

        VStack(alignment: .leading, spacing: 14) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.down.right")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(ReportBrandTheme.textSecondary)
                    Text("Activity Rhythm")
                        .font(ReportBrandTheme.captionFont(size: 14, weight: .medium))
                        .foregroundStyle(ReportBrandTheme.textSecondary)
                }

                Spacer()

                Text(deviceNames.count > 1 ? "All Devices · Hourly" : "Hourly Breakdown")
                    .font(ReportBrandTheme.captionFont(size: 13, weight: .regular))
                    .foregroundStyle(ReportBrandTheme.textSecondary)
            }

            Text(ReportActivityAggregator.formatMinutes(totalMinutes))
                .font(ReportBrandTheme.roundedMetricFont(size: 38, weight: .heavy))
                .foregroundStyle(ReportBrandTheme.textPrimary)

            headlineSummaryView

            // Totals sit above the chart so they are readable without scrolling
            // and can never sit under the floating tab bar.
            totalsRow(target: target)

            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    if let idx = scrubbedHourIndex, idx >= 0 && idx < 24 {
                        let w = hourlyWorkMinutes[idx]
                        let r = hourlyRelaxMinutes[idx]
                        HStack(spacing: 6) {
                            Text(hourRangeLabel(idx))
                                .font(ReportBrandTheme.telemetryFont(size: 11, weight: .bold))
                                .foregroundStyle(ReportBrandTheme.textPrimary)
                            if w + r > 0 {
                                Text("•").foregroundStyle(ReportBrandTheme.textSecondary)
                                if w > 0 {
                                    Text("\(w)m Work")
                                        .font(ReportBrandTheme.captionFont(size: 11, weight: .semibold))
                                        .foregroundStyle(ReportBrandTheme.workGreen)
                                }
                                if r > 0 {
                                    Text("\(r)m Relax")
                                        .font(ReportBrandTheme.captionFont(size: 11, weight: .semibold))
                                        .foregroundStyle(ReportBrandTheme.alertRed)
                                }
                            } else {
                                Text("• No activity")
                                    .font(ReportBrandTheme.captionFont(size: 11, weight: .regular))
                                    .foregroundStyle(ReportBrandTheme.textSecondary)
                            }
                        }
                    } else {
                        HStack(spacing: 8) {
                            Text("HOURLY DISTRIBUTION")
                                .font(ReportBrandTheme.telemetryFont(size: 10, weight: .bold))
                                .tracking(0.8)
                                .foregroundStyle(ReportBrandTheme.textSecondary)

                            Spacer()

                            HStack(spacing: 4) {
                                Text("Work")
                                    .font(ReportBrandTheme.telemetryFont(size: 10, weight: .medium))
                                    .foregroundStyle(ReportBrandTheme.textSecondary)
                            }

                            HStack(spacing: 4) {
                                Text("Relax")
                                    .font(ReportBrandTheme.telemetryFont(size: 10, weight: .medium))
                                    .foregroundStyle(ReportBrandTheme.textSecondary)
                            }
                        }
                    }
                }
                .frame(height: 18)

                GeometryReader { geo in
                    let totalWidth = geo.size.width
                    let colSpacing: CGFloat = 2.5
                    let colWidth = max(4.0, (totalWidth - colSpacing * 23) / 24.0)
                    let maxHeight = geo.size.height

                    HStack(alignment: .bottom, spacing: colSpacing) {
                        ForEach(0..<24, id: \.self) { h in
                            let w = hourlyWorkMinutes[h]
                            let r = hourlyRelaxMinutes[h]
                            let tot = w + r
                            let isScrubbed = (scrubbedHourIndex == h)
                            let barHeight: CGFloat = tot > 0
                                ? max(6.0, min(maxHeight, (CGFloat(tot) / CGFloat(maxTracked)) * maxHeight))
                                : 3.0
                            let wFrac = tot > 0 ? CGFloat(w) / CGFloat(tot) : 0
                            let wHeight = barHeight * wFrac
                            let rHeight = barHeight - wHeight

                            VStack(spacing: 0) {
                                Spacer(minLength: 0)
                                if tot > 0 {
                                    VStack(spacing: 1) {
                                        if rHeight > 0 {
                                            RoundedRectangle(cornerRadius: 2, style: .continuous)
                                                .fill(ReportBrandTheme.alertRed)
                                                .frame(height: max(2, rHeight))
                                        }
                                        if wHeight > 0 {
                                            RoundedRectangle(cornerRadius: 2, style: .continuous)
                                                .fill(ReportBrandTheme.workGreen)
                                                .frame(height: max(2, wHeight))
                                        }
                                    }
                                    .frame(width: colWidth, height: barHeight)
                                    .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
                                } else {
                                    RoundedRectangle(cornerRadius: 1, style: .continuous)
                                        .fill(ReportBrandTheme.divider)
                                        .frame(width: colWidth, height: 2.5)
                                }
                            }
                            .frame(width: colWidth, height: maxHeight)
                            .background(
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .fill(isScrubbed ? ReportBrandTheme.textPrimary.opacity(0.10) : Color.clear)
                            )
                        }
                    }
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 14)
                            .onChanged { val in
                                guard abs(val.translation.width) >= abs(val.translation.height) else { return }
                                let fraction = max(0.0, min(1.0, val.location.x / max(1, totalWidth)))
                                scrubbedHourIndex = min(23, Int(fraction * 24.0))
                            }
                            .onEnded { _ in
                                scrubbedHourIndex = nil
                            }
                    )
                }
                .frame(height: 72)

                HStack {
                    Text("12A")
                    Spacer()
                    Text("6A")
                    Spacer()
                    Text("12P")
                    Spacer()
                    Text("6P")
                    Spacer()
                    Text("11P")
                }
                .font(ReportBrandTheme.telemetryFont(size: 9, weight: .bold))
                .foregroundStyle(ReportBrandTheme.textSecondary)
                .padding(.horizontal, 2)
            }
            .padding(.vertical, 4)
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(ReportBrandTheme.surfaceGraphite)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .strokeBorder(ReportBrandTheme.cardBorder, lineWidth: 0.5)
        )
    }

    @ViewBuilder
    private var headlineSummaryView: some View {
        if workMinutes == 0 && relaxMinutes == 0 {
            HStack(spacing: 5) {
                Image(systemName: "moon.stars")
                    .font(.system(size: 11, weight: .bold))
                Text("No Screen Time recorded for this date")
                    .font(ReportBrandTheme.captionFont(size: 13, weight: .semibold))
            }
            .foregroundStyle(ReportBrandTheme.textSecondary)
        } else if workMinutes >= relaxMinutes {
            let lead = ReportActivityAggregator.formatMinutes(workMinutes - relaxMinutes)
            HStack(spacing: 5) {
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 11, weight: .bold))
                Text(workMinutes == relaxMinutes
                     ? "Balanced 1 : 1 focus & downtime flow"
                     : "+\(lead) more work than relax · \(ratioString) balance")
                    .font(ReportBrandTheme.captionFont(size: 13, weight: .semibold))
            }
            .foregroundStyle(ReportBrandTheme.workGreen)
        } else {
            let lead = ReportActivityAggregator.formatMinutes(relaxMinutes - workMinutes)
            HStack(spacing: 5) {
                Image(systemName: "arrow.down.right")
                    .font(.system(size: 11, weight: .bold))
                Text("+\(lead) more relax than work · \(ratioString) balance")
                    .font(ReportBrandTheme.captionFont(size: 13, weight: .semibold))
            }
            .foregroundStyle(ReportBrandTheme.alertRed)
        }
    }

    private func subMetricCell(label: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(ReportBrandTheme.captionFont(size: 11, weight: .medium))
                .foregroundStyle(ReportBrandTheme.textSecondary)
            Text(value)
                .font(ReportBrandTheme.roundedMetricFont(size: 15, weight: .bold))
                .foregroundStyle(color)
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 4)
    }

    private func hourRangeLabel(_ hour: Int) -> String {
        func fmt(_ h: Int) -> String {
            let norm = ((h % 24) + 24) % 24
            if norm == 0 { return "12 AM" }
            if norm < 12 { return "\(norm) AM" }
            if norm == 12 { return "12 PM" }
            return "\(norm - 12) PM"
        }
        return "\(fmt(hour)) – \(fmt(hour + 1))"
    }
}

// MARK: - App Classes report scene (real names and search live in this process)

struct AppClassesReportConfiguration {
    let rows: [ReportActivityRow]
    let deviceNames: [String]
}

struct AppClassesReportScene: DeviceActivityReportScene {
    let context: DeviceActivityReport.Context
    let content: (AppClassesReportConfiguration) -> AppClassesReportView

    func makeConfiguration(
        representing data: DeviceActivityResults<DeviceActivityData>
    ) async -> AppClassesReportConfiguration {
        let result = await ReportActivityAggregator.collect(from: data)
        return AppClassesReportConfiguration(rows: result.rows, deviceNames: result.deviceNames)
    }
}

struct AppClassesReportView: View {
    let configuration: AppClassesReportConfiguration

    @State private var query: String = ""
    @State private var scope: ReportScopeFilter = .all
    @State private var roleOverrides: [String: ReportItemRole] = [:]
    @State private var splitOverrides: [String: Double] = [:]
    @State private var editingItem: DisplayRow?

    private func effectiveRole(_ row: ReportActivityRow) -> ReportItemRole {
        roleOverrides[row.stableKey] ?? row.role
    }

    private var entries: [AppClassListEntry] {
        AppClassListFilter.entries(
            from: configuration.rows.map {
                (
                    stableKey: $0.stableKey,
                    displayTitleHint: $0.displayTitleHint,
                    role: effectiveRole($0).rawValue
                )
            }
        )
    }

    private var roleFilter: String? {
        switch scope {
        case .all: return nil
        case .work: return ReportItemRole.work.rawValue
        case .relax: return ReportItemRole.relax.rawValue
        case .other: return ReportItemRole.unclassified.rawValue
        }
    }

    struct DisplayRow: Identifiable {
        let row: ReportActivityRow
        let relatedRows: [ReportActivityRow]
        let seconds: TimeInterval
        var id: String { row.stableKey }
    }

    private func mergeKey(for row: ReportActivityRow) -> String {
        let normalized = row.displayTitleHint.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let isGeneric = normalized.isEmpty
            || normalized.hasPrefix("website (")
            || normalized.hasSuffix(" app)")
            || normalized.hasSuffix(" app")
        if !isGeneric && !row.isWebsite {
            return "name:\(normalized)"
        }
        return row.stableKey
    }

    /// One row per app: per-device and duplicate-bundle rows are merged, and their time is summed.
    private var visibleRows: [DisplayRow] {
        let allowed = Set(
            AppClassListFilter.filter(entries, query: query, role: roleFilter).map(\.stableKey)
        )
        var totals: [String: DisplayRow] = [:]
        for row in configuration.rows where allowed.contains(row.stableKey) {
            let key = mergeKey(for: row)
            if let existing = totals[key] {
                let preferNew: Bool = {
                    if existing.row.displayTitleOverride != nil && row.displayTitleOverride == nil {
                        return true
                    }
                    if existing.row.displayTitleOverride == nil && row.displayTitleOverride != nil {
                        return false
                    }
                    return row.durationSeconds > existing.row.durationSeconds
                }()
                var related = existing.relatedRows
                if !related.contains(where: { $0.stableKey == row.stableKey }) {
                    related.append(row)
                }
                totals[key] = DisplayRow(
                    row: preferNew ? row : existing.row,
                    relatedRows: related,
                    seconds: existing.seconds + row.durationSeconds
                )
            } else {
                totals[key] = DisplayRow(row: row, relatedRows: [row], seconds: row.durationSeconds)
            }
        }
        return totals.values.sorted { $0.seconds > $1.seconds }
    }

    var body: some View {
        VStack(spacing: 10) {
            searchField
            scopeChips

            if visibleRows.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.title3)
                        .foregroundStyle(ReportBrandTheme.textSecondary)
                    Text(
                        configuration.rows.isEmpty
                            ? "No Screen Time apps for this period."
                            : "No apps match that name."
                    )
                        .font(ReportBrandTheme.captionFont(size: 13, weight: .medium))
                        .foregroundStyle(ReportBrandTheme.textSecondary)
                }
                .padding(.top, 30)
                Spacer(minLength: 0)
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 8) {
                        ForEach(visibleRows) { item in
                            rowView(item)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 24)
                }
            }
        }
        .padding(.top, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(ReportBrandTheme.canvasMidnight)
        .sheet(item: $editingItem) { item in
            let row = item.row
            AppRoleNativeBottomSheet(
                row: row,
                displayDurationSeconds: item.seconds,
                currentRole: effectiveRole(row),
                splitPercent: splitOverrides[row.stableKey] ?? row.workSplitPercent,
                tabBarClearance: 0,
                onSelectRole: { chosen in
                    for target in item.relatedRows {
                        roleOverrides[target.stableKey] = chosen
                        ReportActivityAggregator.saveRoleOverride(
                            payload: target.payload,
                            stableKey: target.stableKey,
                            to: chosen
                        )
                    }
                },
                onSplitChange: { percent in
                    for target in item.relatedRows {
                        if let percent {
                            splitOverrides[target.stableKey] = percent
                        } else {
                            splitOverrides.removeValue(forKey: target.stableKey)
                        }
                        SharedHostConfigBridge.setAppWorkSplit(stableKey: target.stableKey, workPercent: percent)
                    }
                }
            )
        }
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(ReportBrandTheme.textSecondary)
            TextField("Search apps by name…", text: $query)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .foregroundStyle(ReportBrandTheme.textPrimary)
                .accessibilityIdentifier("appClassesSearchField")
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(ReportBrandTheme.textSecondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(ReportBrandTheme.surfaceGraphite))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(ReportBrandTheme.cardBorder, lineWidth: 1))
        .padding(.horizontal, 16)
    }

    private var scopeChips: some View {
        HStack(spacing: 6) {
            ForEach(ReportScopeFilter.allCases) { item in
                Button {
                    scope = item
                } label: {
                    Text(item.rawValue)
                        .font(ReportBrandTheme.captionFont(size: 12, weight: scope == item ? .bold : .medium))
                        .foregroundStyle(scope == item ? ReportBrandTheme.textPrimary : ReportBrandTheme.textSecondary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            Capsule().fill(
                                scope == item
                                    ? ReportBrandTheme.textPrimary.opacity(0.14)
                                    : ReportBrandTheme.surfaceGraphite
                            )
                        )
                        .overlay(
                            Capsule().strokeBorder(
                                scope == item
                                    ? ReportBrandTheme.textPrimary.opacity(0.28)
                                    : ReportBrandTheme.cardBorder,
                                lineWidth: 1
                            )
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
    }

    private func rowView(_ item: DisplayRow) -> some View {
        let row = item.row
        let seconds = item.seconds
        let role = effectiveRole(row)
        let tint: Color = {
            switch role {
            case .work: return ReportBrandTheme.workGreen
            case .relax: return ReportBrandTheme.alertRed
            case .unclassified: return ReportBrandTheme.textSecondary
            }
        }()

        return Button {
            editingItem = item
        } label: {
            HStack(spacing: 10) {
                ReportActivityAggregator.tokenLabel(row.payload, titleOverride: row.displayTitleOverride)
                    .lineLimit(1)

                Spacer(minLength: 8)

                Text(ReportActivityAggregator.formatDuration(seconds))
                    .font(ReportBrandTheme.roundedMetricFont(size: 13, weight: .bold))
                    .foregroundStyle(ReportBrandTheme.textSecondary)

                Text(role.rawValue.uppercased())
                    .font(ReportBrandTheme.telemetryFont(size: 9, weight: .bold))
                    .foregroundStyle(tint)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(tint.opacity(0.14), in: Capsule())
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(ReportBrandTheme.surfaceGraphite))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(ReportBrandTheme.cardBorder, lineWidth: 0.5)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("appClassRow")
    }
}

// MARK: - Report Sheet Dismissal

/// The host cannot close the extension's sheet directly. It advances a shared
/// token instead; close the sheet when the token moves.
private struct ReportSheetDismissal: ViewModifier {
    @Binding var editingRow: ReportActivityRow?

    func body(content: Content) -> some View {
        content.task {
            var seenToken = ReportSheetSignal.dismissToken()
            while !Task.isCancelled {
                try? await Task.sleep(
                    nanoseconds: UInt64(ReportSheetSignal.pollInterval * 1_000_000_000)
                )
                let token = ReportSheetSignal.dismissToken()
                guard token != seenToken else { continue }
                seenToken = token
                guard editingRow != nil else { continue }
                // Remove the sheet at once; the host opens Log Session a
                // moment later and the two must not overlap.
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    editingRow = nil
                }
            }
        }
    }
}

extension View {
    func dismissReportSheetWhenRequested(editingRow: Binding<ReportActivityRow?>) -> some View {
        modifier(ReportSheetDismissal(editingRow: editingRow))
    }
}
