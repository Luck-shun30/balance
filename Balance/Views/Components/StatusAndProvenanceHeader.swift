import SwiftUI

public struct StatusAndProvenanceHeader: View {
    @EnvironmentObject private var store: AppDataStore
    public var onOpenManualAdjustment: () -> Void
    public var onOpenPermissionsInfo: () -> Void

    @State private var isRefreshing = false

    public init(
        onOpenManualAdjustment: @escaping () -> Void,
        onOpenPermissionsInfo: @escaping () -> Void
    ) {
        self.onOpenManualAdjustment = onOpenManualAdjustment
        self.onOpenPermissionsInfo = onOpenPermissionsInfo
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: BrandTheme.spacingSM) {
            HStack(spacing: BrandTheme.spacingSM) {
                // Provenance Pill
                Menu {
                    Section("Data Source Mode") {
                        Button {
                            store.setDataSource(.sampleData)
                        } label: {
                            Label(
                                "Explore Sample Data",
                                systemImage: store.preferences.activeDataSource == .sampleData ? "checkmark.circle.fill" : "sparkles.rectangle.stack"
                            )
                        }

                        Button {
                            store.setDataSource(.manualOnly)
                        } label: {
                            Label(
                                "Personal Manual Mode",
                                systemImage: store.preferences.activeDataSource == .manualOnly ? "checkmark.circle.fill" : "square.and.pencil"
                            )
                        }

                        if store.permissionState == .authorized {
                            Button {
                                store.setDataSource(.liveScreenTime)
                            } label: {
                                Label(
                                    "Live Screen Time Mode",
                                    systemImage: store.preferences.activeDataSource == .liveScreenTime ? "checkmark.circle.fill" : "hourglass"
                                )
                            }
                        }
                    }
                    Section {
                        Button {
                            onOpenPermissionsInfo()
                        } label: {
                            Label("Screen Time Status & Limits", systemImage: "info.circle")
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: provenanceIcon)
                            .font(.caption.weight(.semibold))
                        Text(store.preferences.activeDataSource.badgeTitle)
                            .font(.caption.weight(.bold))
                            .tracking(0.4)
                        Image(systemName: "chevron.down")
                            .font(.caption2.weight(.bold))
                    }
                    .foregroundStyle(provenanceForeground)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        Capsule()
                            .fill(BrandTheme.raisedSurface)
                    )
                    .overlay(
                        Capsule()
                            .strokeBorder(provenanceBorder, lineWidth: 1)
                    )
                }
                .accessibilityLabel("Active data source: \(store.preferences.activeDataSource.badgeTitle). Double tap to switch data source.")

                Spacer(minLength: 8)

                // Freshness / Refresh Control
                Button {
                    Task {
                        isRefreshing = true
                        await store.refreshActivityData()
                        isRefreshing = false
                    }
                } label: {
                    HStack(spacing: 6) {
                        if isRefreshing || store.refreshState.status == .refreshing {
                            ProgressView()
                                .controlSize(.mini)
                                .tint(BrandTheme.textPrimary)
                        } else {
                            Image(systemName: store.refreshState.isStale() ? "exclamationmark.arrow.trianglehead.2.clockwise.rotate.90" : "arrow.clockwise")
                                .font(.caption.weight(.semibold))
                        }
                        Text(lastUpdatedShortText)
                            .font(.caption.monospacedDigit())
                    }
                    .foregroundStyle(store.refreshState.isStale() ? BrandTheme.textPrimary : BrandTheme.textSecondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .selectiveGlass(in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(lastUpdatedShortText). Double tap to refresh activity summary.")
            }

            // Stale Data Notice (Brief non-intrusive alert when snapshot is delayed)
            if store.refreshState.isStale() {
                HStack(spacing: 8) {
                    Image(systemName: "clock.badge.exclamationmark")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(BrandTheme.relaxNeutral)
                    Text("Snapshot delayed • Last refreshed \(formattedTimeOnly(store.refreshState.lastSuccessAt))")
                        .font(BrandTheme.captionFont(size: 11, weight: .medium))
                        .foregroundStyle(BrandTheme.textSecondary)
                    Spacer()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(BrandTheme.surfaceGraphite)
                )
            }

            // Unobtrusive Screen Time Notice when authorization is needed
            if store.permissionState == .denied || store.permissionState == .restricted {
                HStack(spacing: 8) {
                    Image(systemName: "lock.shield")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(BrandTheme.workGreen)
                    Text("Screen Time access disabled. Using manual logging.")
                        .font(BrandTheme.captionFont(size: 11, weight: .medium))
                        .foregroundStyle(BrandTheme.textSecondary)
                    Spacer()
                    Button("Settings") {
                        onOpenPermissionsInfo()
                    }
                    .font(BrandTheme.captionFont(size: 11, weight: .bold))
                    .foregroundStyle(BrandTheme.workGreen)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(BrandTheme.surfaceGraphite)
                )
            }

            // Storage Recovery Banner if any
            if let storageError = store.storageErrorBanner {
                HStack(spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(BrandTheme.alertRed)
                    Text(storageError)
                        .font(.caption)
                        .foregroundStyle(BrandTheme.textPrimary)
                    Spacer()
                    Button("Dismiss") {
                        store.storageErrorBanner = nil
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(BrandTheme.textSecondary)
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: BrandTheme.controlCornerRadius, style: .continuous)
                        .fill(BrandTheme.surfaceGraphite)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: BrandTheme.controlCornerRadius, style: .continuous)
                        .strokeBorder(BrandTheme.alertRed, lineWidth: 1)
                )
            }
        }
    }

    private var provenanceIcon: String {
        switch store.preferences.activeDataSource {
        case .sampleData: return "sparkles.rectangle.stack"
        case .manualOnly: return "square.and.pencil"
        case .liveScreenTime: return "hourglass"
        }
    }

    private var provenanceForeground: Color {
        switch store.preferences.activeDataSource {
        case .sampleData: return BrandTheme.workGreen
        case .manualOnly: return BrandTheme.textPrimary
        case .liveScreenTime: return BrandTheme.workGreen
        }
    }

    private var provenanceBorder: Color {
        switch store.preferences.activeDataSource {
        case .sampleData: return BrandTheme.workGreen.opacity(0.6)
        case .manualOnly: return BrandTheme.divider
        case .liveScreenTime: return BrandTheme.workGreen.opacity(0.6)
        }
    }

    private var lastUpdatedShortText: String {
        guard let date = store.refreshState.lastSuccessAt else {
            return "Not updated yet"
        }
        if store.refreshState.isStale() {
            return "Stale • \(formattedTimeOnly(date))"
        }
        return "Updated \(formattedTimeOnly(date))"
    }

    private func formattedTimeOnly(_ date: Date?) -> String {
        guard let date else { return "—" }
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        return formatter.string(from: date)
    }
}
