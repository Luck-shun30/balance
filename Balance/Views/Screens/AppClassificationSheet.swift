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
    @State private var showAddCustomAppSheet: Bool = false
    @State private var newAppName: String = ""
    @State private var newAppCategory: String = "Productivity"
    @State private var newAppClass: AppCategoryClass = .work
    @State private var showFamilyPicker: Bool = false

    public init() {}

    public var body: some View {
        let report30 = store.report(for: .trailing30Days)
        let usageByToken = Dictionary(uniqueKeysWithValues: report30.appSummaries.map { ($0.stableTokenID, $0.durationMinutes) })

        NavigationStack {
            ZStack {
                BrandTheme.canvasMidnight.ignoresSafeArea()

                VStack(spacing: 0) {
                    // Explanation Banner & Filter Pills
                    VStack(alignment: .leading, spacing: BrandTheme.spacingSM) {
                        Text("Classifications affect only Work / Relax summaries on this device. Each app belongs to one class; your newest choice recalculates all totals immediately.")
                            .font(.caption)
                            .foregroundStyle(BrandTheme.textSecondary)

                        // Search Field
                        HStack(spacing: 8) {
                            Image(systemName: "magnifyingglass")
                                .foregroundStyle(BrandTheme.textSecondary)
                            TextField("Search apps or categories…", text: $searchText)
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

                        // Filter Pills
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                filterChip(title: "All (\(store.classifications.count))", isSelected: selectedFilter == nil) {
                                    selectedFilter = nil
                                }
                                ForEach(AppCategoryClass.allCases) { cls in
                                    let count = store.classifications.filter { $0.classification == cls }.count
                                    filterChip(
                                        title: "\(cls.displayName) (\(count))",
                                        symbol: cls.symbolName,
                                        isSelected: selectedFilter == cls
                                    ) {
                                        selectedFilter = cls
                                    }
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
                        VStack(spacing: BrandTheme.spacingSM) {
                            #if canImport(FamilyControls) && os(iOS)
                            if store.permissionState == .authorized {
                                Button {
                                    showFamilyPicker = true
                                } label: {
                                    HStack {
                                        Image(systemName: "plus.app.fill")
                                            .foregroundStyle(BrandTheme.workGreen)
                                        Text("Select Installed Apps via Screen Time Picker")
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(BrandTheme.textPrimary)
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .font(.caption)
                                            .foregroundStyle(BrandTheme.textSecondary)
                                    }
                                    .graphiteCard(padding: 14)
                                }
                                .buttonStyle(.plain)
                            }
                            #endif

                            ForEach(filteredApps) { item in
                                appRow(item: item, recentMinutes: usageByToken[item.stableTokenID] ?? 0)
                            }

                            if filteredApps.isEmpty {
                                VStack(spacing: 8) {
                                    Image(systemName: "magnifyingglass")
                                        .font(.title2)
                                        .foregroundStyle(BrandTheme.textSecondary)
                                    Text("No matching apps in this filter.")
                                        .font(.subheadline.weight(.medium))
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
            .navigationTitle("App Classification")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(isMultiSelectMode ? "Done Selecting" : "Select Multiple") {
                        isMultiSelectMode.toggle()
                        if !isMultiSelectMode {
                            selectedTokenIDs.removeAll()
                        }
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(BrandTheme.workGreen)
                }

                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 12) {
                        Button {
                            showAddCustomAppSheet = true
                        } label: {
                            Image(systemName: "plus")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(BrandTheme.workGreen)
                        }
                        .accessibilityLabel("Add app entry")

                        Button("Done") {
                            dismiss()
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(BrandTheme.textPrimary)
                    }
                }
            }
            .sheet(isPresented: $showAddCustomAppSheet) {
                addCustomAppSheet
            }
            #if canImport(FamilyControls) && os(iOS)
            .familyActivityPicker(
                headerText: "Select Apps from iOS Screen Time",
                footerText: "Opaque application tokens are stored locally on your device.",
                isPresented: $showFamilyPicker,
                selection: $screenTimeService.workSelection
            )
            .onChange(of: showFamilyPicker) { _, isPresented in
                if !isPresented {
                    screenTimeService.saveSelectionsAndSyncTokens(into: store)
                }
            }
            #endif
        }
    }

    private var filteredApps: [AppClassification] {
        store.classifications.filter { item in
            let matchesFilter = (selectedFilter == nil || item.classification == selectedFilter)
            let matchesSearch = searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                || item.displayName.localizedCaseInsensitiveContains(searchText)
                || item.categoryName.localizedCaseInsensitiveContains(searchText)
            return matchesFilter && matchesSearch
        }
    }

    private var bulkActionBar: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("\(selectedTokenIDs.count) selected")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(BrandTheme.textPrimary)
                Spacer()
                Button("Select All Shown") {
                    selectedTokenIDs = Set(filteredApps.map(\.stableTokenID))
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(BrandTheme.workGreen)
            }

            HStack(spacing: 8) {
                ForEach(AppCategoryClass.allCases) { cls in
                    Button {
                        store.setBulkClassification(for: selectedTokenIDs, to: cls)
                        selectedTokenIDs.removeAll()
                        isMultiSelectMode = false
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: cls.symbolName)
                                .font(.caption2)
                            Text(cls.displayName)
                                .font(.caption2.weight(.bold))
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

        return HStack(spacing: 12) {
            if isMultiSelectMode {
                Button {
                    if isSelected {
                        selectedTokenIDs.remove(item.stableTokenID)
                    } else {
                        selectedTokenIDs.insert(item.stableTokenID)
                    }
                } label: {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(isSelected ? BrandTheme.workGreen : BrandTheme.textSecondary)
                }
                .buttonStyle(.plain)
            }

            appIconView(for: item)

            VStack(alignment: .leading, spacing: 2) {
                Text(item.displayName)
                    .font(BrandTheme.displayFont(size: 15, weight: .bold))
                    .foregroundStyle(BrandTheme.textPrimary)
                HStack(spacing: 6) {
                    Text(item.categoryName)
                        .font(BrandTheme.captionFont(size: 11, weight: .regular))
                        .foregroundStyle(BrandTheme.textSecondary)
                    if recentMinutes > 0 {
                        Text("• 30d: \(DurationFormatting.shortHoursMinutes(minutes: recentMinutes))")
                            .font(BrandTheme.captionFont(size: 11, weight: .semibold).monospacedDigit())
                            .foregroundStyle(BrandTheme.textSecondary)
                    }
                }
            }

            Spacer()

            // Class Segmented / Menu Selector
            Menu {
                ForEach(AppCategoryClass.allCases) { cls in
                    Button {
                        store.setClassification(for: item.stableTokenID, to: cls)
                    } label: {
                        Label(
                            "\(cls.displayName) — \(cls.shortDescription)",
                            systemImage: item.classification == cls ? "checkmark" : cls.symbolName
                        )
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: item.classification.symbolName)
                        .font(.caption2.weight(.bold))
                    Text(item.classification.displayName)
                        .font(BrandTheme.captionFont(size: 12, weight: .bold))
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption2)
                }
                .foregroundStyle(BrandTheme.color(for: item.classification))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Capsule().fill(Color.white))
                .overlay(Capsule().strokeBorder(Color.black, lineWidth: 1.5))
            }
            .accessibilityLabel("\(item.displayName), classified as \(item.classification.displayName). Double tap to change class.")
        }
        .neoBrutalCard(
            offsetColor: item.classification == .work ? BrandTheme.shadowMint : (item.classification == .relax ? BrandTheme.shadowPeach : BrandTheme.shadowBlack),
            padding: 12,
            cornerRadius: 16,
            offsetX: 2.5,
            offsetY: 2.5
        )
    }

    @ViewBuilder
    private func appIconView(for item: AppClassification) -> some View {
        #if canImport(FamilyControls) && os(iOS)
        if let token = screenTimeService.appTokensByStableID[item.stableTokenID] {
            Label(token)
                .labelStyle(.iconOnly)
                .frame(width: 38, height: 38)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(Color.black, lineWidth: 1.5)
                )
        } else {
            fallbackAppIcon(for: item)
        }
        #else
        fallbackAppIcon(for: item)
        #endif
    }

    private func fallbackAppIcon(for item: AppClassification) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(BrandTheme.color(for: item.classification).opacity(0.15))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(Color.black, lineWidth: 1.5)
                )
            Image(systemName: item.symbolName)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(BrandTheme.color(for: item.classification))
        }
        .frame(width: 38, height: 38)
    }

    private func filterChip(
        title: String,
        symbol: String? = nil,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let symbol {
                    Image(systemName: symbol)
                        .font(.caption2)
                }
                Text(title)
                    .font(.caption.weight(.semibold))
            }
            .foregroundStyle(isSelected ? BrandTheme.midnightFixed : BrandTheme.textPrimary)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(
                Capsule().fill(isSelected ? BrandTheme.workGreen : BrandTheme.surfaceGraphite)
            )
            .overlay(
                Capsule().strokeBorder(isSelected ? BrandTheme.workGreen : BrandTheme.divider, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var addCustomAppSheet: some View {
        NavigationStack {
            ZStack {
                BrandTheme.canvasMidnight.ignoresSafeArea()
                VStack(alignment: .leading, spacing: BrandTheme.spacingLG) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("App or Category Name")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(BrandTheme.textSecondary)
                        TextField("e.g. VS Code Remote, Kindle, Audible", text: $newAppName)
                            .padding(12)
                            .foregroundStyle(BrandTheme.textPrimary)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(BrandTheme.surfaceGraphite)
                            )
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Category Label")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(BrandTheme.textSecondary)
                        TextField("e.g. Productivity, Reading", text: $newAppCategory)
                            .padding(12)
                            .foregroundStyle(BrandTheme.textPrimary)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(BrandTheme.surfaceGraphite)
                            )
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Assigned Class")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(BrandTheme.textSecondary)
                        Picker("Class", selection: $newAppClass) {
                            ForEach(AppCategoryClass.allCases) { cls in
                                Text(cls.displayName).tag(cls)
                            }
                        }
                        .pickerStyle(.segmented)
                    }

                    Spacer()
                }
                .padding(BrandTheme.screenGutter)
            }
            .navigationTitle("Add App Entry")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        showAddCustomAppSheet = false
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        store.registerCustomOrDetectedApp(
                            displayName: newAppName,
                            categoryName: newAppCategory,
                            classification: newAppClass
                        )
                        newAppName = ""
                        showAddCustomAppSheet = false
                    }
                    .disabled(newAppName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .presentationDetents([.medium])
    }
}
