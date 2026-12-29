import SwiftUI
#if canImport(FamilyControls) && os(iOS)
import FamilyControls
import DeviceActivity
#if canImport(_DeviceActivity_SwiftUI)
import _DeviceActivity_SwiftUI
#endif
#endif

public struct AppClassificationSheet: View {
    @EnvironmentObject private var store: AppDataStore
    @EnvironmentObject private var screenTimeService: ScreenTimeAuthorizationService
    @Environment(\.dismiss) private var dismiss

    @State private var searchText: String = ""
    @State private var selectedFilter: AppCategoryClass? = nil
    @State private var isMultiSelectMode: Bool = false
    @State private var selectedTokenIDs: Set<String> = []
    @State private var editingApp: HostEditableAppItem? = nil
    #if canImport(FamilyControls) && os(iOS)
    @State private var showWorkPicker: Bool = false
    @State private var showRelaxPicker: Bool = false
    #endif

    public init() {}

    public var body: some View {
        let report30 = store.report(for: .trailing30Days)
        let usageByToken = Dictionary(uniqueKeysWithValues: report30.appSummaries.map { ($0.stableTokenID, $0.durationMinutes) })

        NavigationStack {
            ZStack {
                BrandTheme.canvasMidnight.ignoresSafeArea()

                VStack(spacing: 0) {
                    // Screen Time App Selection Bar (Opal / One Sec style)
                    #if canImport(FamilyControls) && os(iOS)
                    HStack(spacing: 10) {
                        Button {
                            HapticManager.selection()
                            showWorkPicker = true
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "plus.circle.fill")
                                    .foregroundStyle(BrandTheme.workGreen)
                                Text("Work Apps (\(screenTimeService.workSelection.applicationTokens.count + screenTimeService.workSelection.categoryTokens.count + screenTimeService.workSelection.webDomainTokens.count))")
                                    .font(BrandTheme.captionFont(size: 12, weight: .bold))
                                    .foregroundStyle(BrandTheme.textPrimary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(BrandTheme.surfaceGraphite))
                            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(BrandTheme.workGreen.opacity(0.45), lineWidth: 1))
                        }
                        .familyActivityPicker(isPresented: $showWorkPicker, selection: $screenTimeService.workSelection)
                        .onChange(of: screenTimeService.workSelection) { _, _ in
                            screenTimeService.saveSelectionsAndSyncTokens(into: store)
                            screenTimeService.startDailyMonitoring()
                        }

                        Button {
                            HapticManager.selection()
                            showRelaxPicker = true
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "plus.circle.fill")
                                    .foregroundStyle(BrandTheme.alertRed)
                                Text("Relax Apps (\(screenTimeService.relaxSelection.applicationTokens.count + screenTimeService.relaxSelection.categoryTokens.count + screenTimeService.relaxSelection.webDomainTokens.count))")
                                    .font(BrandTheme.captionFont(size: 12, weight: .bold))
                                    .foregroundStyle(BrandTheme.textPrimary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(BrandTheme.surfaceGraphite))
                            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(BrandTheme.alertRed.opacity(0.45), lineWidth: 1))
                        }
                        .familyActivityPicker(isPresented: $showRelaxPicker, selection: $screenTimeService.relaxSelection)
                        .onChange(of: screenTimeService.relaxSelection) { _, _ in
                            screenTimeService.saveSelectionsAndSyncTokens(into: store)
                            screenTimeService.startDailyMonitoring()
                        }
                    }
                    .padding(.horizontal, BrandTheme.screenGutter)
                    .padding(.top, BrandTheme.spacingMD)
                    #endif

                    if isLiveReportMode {
                        liveAppClassList
                    } else {
                    // Filter Pills & Search
                    VStack(alignment: .leading, spacing: BrandTheme.spacingSM) {
                        // Search Field
                        HStack(spacing: 8) {
                            Image(systemName: "magnifyingglass")
                                .foregroundStyle(BrandTheme.textSecondary)
                            TextField("Search selected apps & sites…", text: $searchText)
                                .font(BrandTheme.captionFont(size: 15))
                                .textInputAutocapitalization(.never)
                                .foregroundStyle(BrandTheme.textPrimary)
                            if !searchText.isEmpty {
                                Button {
                                    searchText = ""
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundStyle(BrandTheme.textSecondary)
                                }
                            }
                        }
                        .padding(10)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(BrandTheme.surfaceGraphite)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(BrandTheme.divider, lineWidth: 1)
                        )

                        // Filter Pills — four equal chips, so every class stays on screen.
                        HStack(spacing: 6) {
                            filterChip(
                                title: "All \(searchableApps.count)",
                                isSelected: selectedFilter == nil
                            ) {
                                selectedFilter = nil
                            }
                            ForEach(filterOptions, id: \.self) { cls in
                                filterChip(
                                    title: "\(cls.displayName) \(searchableApps.filter { $0.classification == cls }.count)",
                                    isSelected: selectedFilter == cls
                                ) {
                                    selectedFilter = cls
                                }
                            }
                        }
                    }
                    .padding(.horizontal, BrandTheme.screenGutter)
                    .padding(.vertical, BrandTheme.spacingMD)

                    // Multi-Select Bulk Action Bar
                    if isMultiSelectMode {
                        bulkActionBar
                    }

                    // App List
                    ScrollView {
                        LazyVStack(spacing: BrandTheme.spacingSM) {
                            ForEach(filteredApps) { item in
                                appRow(item: item, recentMinutes: usageByToken[item.stableTokenID] ?? 0)
                            }

                            if filteredApps.isEmpty {
                                VStack(spacing: 8) {
                                    Image(systemName: "magnifyingglass")
                                        .font(.title2)
                                        .foregroundStyle(BrandTheme.textSecondary)
                                    Text("No matching apps in this filter.")
                                        .font(BrandTheme.captionFont(size: 15, weight: .medium))
                                        .foregroundStyle(BrandTheme.textPrimary)
                                }
                                .padding(.vertical, 40)
                            }
                        }
                        .padding(.horizontal, BrandTheme.screenGutter)
                        .padding(.bottom, 32)
                    }
                    }
                }
            }
            // Above this size the wheels and filters no longer fit a small iPhone.
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .navigationTitle("App Classes")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(item: $editingApp) { item in
                HostAppNativeRoleSheet(item: item)
                    .environmentObject(store)
            }
            .toolbar {
                if !isLiveReportMode {
                    ToolbarItem(placement: .topBarLeading) {
                        Button(isMultiSelectMode ? "Cancel" : "Select") {
                            isMultiSelectMode.toggle()
                            if !isMultiSelectMode {
                                selectedTokenIDs.removeAll()
                            }
                        }
                        .accessibilityLabel(isMultiSelectMode ? "Exit multi-select" : "Select multiple apps")
                        .font(BrandTheme.captionFont(size: 15, weight: .semibold))
                        .foregroundStyle(BrandTheme.workGreen)
                    }
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .font(BrandTheme.captionFont(size: 15, weight: .semibold))
                    .foregroundStyle(BrandTheme.textPrimary)
                }
            }
        }
    }

    private let filterOptions: [AppCategoryClass] = [.work, .relax, .unclassified]

    /// On a real device the class list is rendered by the report extension, where the
    /// real Screen Time app names live. The host list stays for sample / simulator mode.
    private var isLiveReportMode: Bool {
        #if canImport(FamilyControls) && os(iOS) && !targetEnvironment(simulator)
        return DeviceActivityReportAvailability.isEnabled &&
            screenTimeService.systemAuthorizationApproved &&
            store.preferences.activeDataSource == .liveScreenTime
        #else
        return false
        #endif
    }

    @ViewBuilder
    private var liveAppClassList: some View {
        #if canImport(FamilyControls) && os(iOS)
        DeviceActivityReport(.appClasses, filter: liveAppClassListFilter)
            .id("app-classes-\(store.hostConfigRevision)")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        #else
        EmptyView()
        #endif
    }

    #if canImport(FamilyControls) && os(iOS)
    private var liveAppClassListFilter: DeviceActivityFilter {
        let calendar = Calendar.current
        let end = Date()
        let start = calendar.date(byAdding: .day, value: -6, to: calendar.startOfDay(for: end)) ?? end
        return DeviceActivityFilter(
            segment: .daily(during: DateInterval(start: start, end: end)),
            users: .all,
            devices: .all
        )
    }
    #endif

    /// Every classification the user can act on, before the search and class filter.
    private var searchableApps: [AppClassification] {
        store.classifications.filter { item in
            !item.stableTokenID.hasPrefix("token.app.") &&
            !AppDataStore.legacyCategoryTokens.contains(item.stableTokenID) &&
            !AppDataStore.legacyCategoryNames.contains(item.displayName)
        }
    }

    private var filteredApps: [AppClassification] {
        let query = ClassificationSearch.normalize(searchText)
        return searchableApps.filter { item in
            let matchesFilter = (selectedFilter == nil || item.classification == selectedFilter)
            let matchesSearch = query.isEmpty || ClassificationSearch.haystack(for: item).contains(query)
            return matchesFilter && matchesSearch
        }
    }

    private var bulkActionBar: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("\(selectedTokenIDs.count) selected")
                    .font(BrandTheme.captionFont(size: 12, weight: .bold))
                    .foregroundStyle(BrandTheme.textPrimary)
                Spacer()
                Button("Select All Shown") {
                    selectedTokenIDs = Set(filteredApps.map(\.stableTokenID))
                }
                .font(BrandTheme.captionFont(size: 12, weight: .semibold))
                .foregroundStyle(BrandTheme.workGreen)
            }

            HStack(spacing: 8) {
                ForEach(AppCategoryClass.allCases) { cls in
                    Button {
                        store.setBulkClassification(for: selectedTokenIDs, to: cls)
                        // Same as a single change: the live report must follow it too.
                        for tokenID in selectedTokenIDs {
                            MultiDeviceReportBridge.saveRoleOverrideFromHostApp(stableKey: tokenID, roleRawValue: cls.displayName)
                        }
                        selectedTokenIDs.removeAll()
                        isMultiSelectMode = false
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: cls.symbolName)
                                .font(.caption2)
                            Text(cls.displayName)
                                .font(BrandTheme.captionFont(size: 11, weight: .bold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.5)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .foregroundStyle(BrandTheme.textPrimary)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(BrandTheme.raisedSurface)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(BrandTheme.color(for: cls), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(selectedTokenIDs.isEmpty)
                }
            }
        }
        .padding(.horizontal, BrandTheme.screenGutter)
        .padding(.vertical, 10)
        .background(BrandTheme.surfaceGraphite)
        .overlay(alignment: .bottom) {
            Rectangle().fill(BrandTheme.divider).frame(height: 1)
        }
    }

    private func appRow(item: AppClassification, recentMinutes: Int) -> some View {
        let isSelected = selectedTokenIDs.contains(item.stableTokenID)
        let isWork = item.classification == .work
        let isRelax = item.classification == .relax
        let tagColor = isWork ? BrandTheme.workGreen : (isRelax ? BrandTheme.alertRed : BrandTheme.textSecondary)
        let content = appRowContent(item: item, recentMinutes: recentMinutes, isSelected: isSelected, tagColor: tagColor)

        if isMultiSelectMode {
            return AnyView(
                Button {
                    if isSelected {
                        selectedTokenIDs.remove(item.stableTokenID)
                    } else {
                        selectedTokenIDs.insert(item.stableTokenID)
                    }
                } label: {
                    content
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            )
        }

        return AnyView(
            Button {
                HapticManager.selection()
                editingApp = HostEditableAppItem(
                    stableTokenID: item.stableTokenID,
                    displayName: item.displayName,
                    symbolName: item.symbolName,
                    deviceBadge: item.deviceBadge,
                    durationMinutes: recentMinutes,
                    currentClass: item.classification
                )
            } label: {
                content
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens class and split time settings.")
        )
    }

    @ViewBuilder
    private func rowBadges(item: AppClassification, recentMinutes: Int, tagColor: Color) -> some View {
        let isWork = item.classification == .work
        let isRelax = item.classification == .relax

        // Device Badge
        HStack(spacing: 3) {
            Image(systemName: item.deviceIcon)
                .font(.system(size: 8, weight: .semibold))
            Text(item.deviceBadge.uppercased())
                .font(BrandTheme.telemetryFont(size: 9, weight: .bold))
        }
        .padding(.horizontal, 5)
        .padding(.vertical, 1.5)
        .background(Capsule().fill(BrandTheme.raisedSurface))
        .foregroundStyle(BrandTheme.textSecondary)

        // Color-Coded Classification Badge
        let tagText: String = {
            if item.isWebsite {
                return isWork ? "WORK SITE" : (isRelax ? "RELAX SITE" : "SITE")
            }
            if item.stableTokenID.contains(".cat.") {
                return isWork ? "WORK CATEGORY" : (isRelax ? "RELAX CATEGORY" : "CATEGORY")
            }
            return isWork ? "WORK APP" : (isRelax ? "RELAX APP" : "APP")
        }()

        Text(tagText)
            .font(BrandTheme.telemetryFont(size: 9, weight: .bold))
            .padding(.horizontal, 5)
            .padding(.vertical, 1.5)
            .background(Capsule().fill(tagColor.opacity(0.16)))
            .foregroundStyle(tagColor)

        if recentMinutes > 0 {
            Text("• 30d: \(DurationFormatting.shortHoursMinutes(minutes: recentMinutes))")
                .font(BrandTheme.captionFont(size: 11, weight: .semibold).monospacedDigit())
                .foregroundStyle(BrandTheme.textSecondary)
        }
    }

    private func appRowContent(item: AppClassification, recentMinutes: Int, isSelected: Bool, tagColor: Color) -> some View {
        HStack(spacing: 12) {
            if isMultiSelectMode {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? BrandTheme.workGreen : BrandTheme.textSecondary)
            }

            VStack(alignment: .leading, spacing: 5) {
                SystemTokenRowLabel(
                    tokenID: item.stableTokenID,
                    fallbackName: ClassificationSearch.friendlyName(item.displayName),
                    fallbackSymbol: item.symbolName,
                    tintColor: tagColor
                )

                // Side by side, or stacked when large text or a small screen leaves no room.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 6) { rowBadges(item: item, recentMinutes: recentMinutes, tagColor: tagColor) }
                    VStack(alignment: .leading, spacing: 3) { rowBadges(item: item, recentMinutes: recentMinutes, tagColor: tagColor) }
                }
                .lineLimit(1)
            }

            Spacer()

            if let split = store.workSplitPercent(for: item.stableTokenID) {
                Text("SPLIT \(Int(split.rounded()))% WORK")
                    .font(BrandTheme.telemetryFont(size: 9, weight: .bold))
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1.5)
                    .background(Capsule().fill(tagColor.opacity(0.16)))
                    .foregroundStyle(tagColor)
            }

            HStack(spacing: 5) {
                Image(systemName: item.classification.symbolName)
                    .font(.caption2.weight(.bold))
                Text(item.classification.displayName)
                    .font(BrandTheme.captionFont(size: 12, weight: .bold))
                Image(systemName: "chevron.right")
                    .font(.caption2)
                    .foregroundStyle(BrandTheme.textSecondary)
            }
            .foregroundStyle(BrandTheme.color(for: item.classification))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Capsule().fill(BrandTheme.surfaceGraphite))
            .overlay(Capsule().strokeBorder(BrandTheme.cardBorder, lineWidth: 0.5))
        }
        .telemetryCard(padding: 12, cornerRadius: 14)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(item.displayName), classified as \(item.classification.displayName).\(isMultiSelectMode ? "" : " Double tap to change class or split time.")")
    }

    private func filterChip(
        title: String,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Text(title)
                    .font(BrandTheme.captionFont(size: 11, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .foregroundStyle(isSelected ? BalanceDesign.onAction : BrandTheme.textPrimary)
            .padding(.horizontal, 6)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity)
            .background(
                Capsule().fill(isSelected ? BrandTheme.workGreen : BrandTheme.surfaceGraphite)
            )
            .overlay(
                Capsule().strokeBorder(isSelected ? BrandTheme.workGreen : BrandTheme.divider, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

/// Search and naming helpers for the class list.
/// Bundle IDs and stored tokens are not readable names, so the search compares a
/// normalized form of every field a person might type.
enum ClassificationSearch {
    static func normalize(_ text: String) -> String {
        text.lowercased().filter { $0.isLetter || $0.isNumber }
    }

    /// "com.freebuff.desktop" becomes "Freebuff" so a bundle ID never shows as the title.
    static func friendlyName(_ raw: String) -> String {
        AppNameResolver.displayName(raw)
    }

    /// Everything a person may type for one app: name, category, and bundle ID parts.
    static func haystack(for item: AppClassification) -> String {
        let bundleParts = item.stableTokenID
            .split(separator: ".")
            .joined(separator: " ")
        return normalize(
            [item.displayName, friendlyName(item.displayName), item.categoryName, bundleParts]
                .joined(separator: " ")
        )
    }
}
