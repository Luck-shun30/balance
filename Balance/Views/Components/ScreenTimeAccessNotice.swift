import SwiftUI

/// Says when the numbers on screen are not live Screen Time data, and leads to the fix.
/// Shows nothing while live access works.
public struct ScreenTimeAccessNotice: View {
    @EnvironmentObject private var store: AppDataStore
    @EnvironmentObject private var screenTimeService: ScreenTimeAuthorizationService
    public var onOpenPermissionsInfo: () -> Void

    public init(onOpenPermissionsInfo: @escaping () -> Void) {
        self.onOpenPermissionsInfo = onOpenPermissionsInfo
    }

    public var body: some View {
        if store.preferences.activeDataSource == .sampleData {
            notice(
                icon: "sparkles.rectangle.stack",
                title: "Sample Data",
                message: "These numbers are examples, not your activity.",
                action: "Change"
            )
        } else if store.permissionState != .authorized {
            notice(
                icon: "exclamationmark.shield",
                title: store.permissionState.displayTitle,
                message: screenTimeService.accessMessage(for: store.permissionState),
                action: store.permissionState == .notDetermined ? "Set Up" : "Try Again"
            )
        }
    }

    private func notice(icon: String, title: String, message: String, action: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(BrandTheme.accentBlue)

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(BrandTheme.displayFont(size: 13, weight: .bold))
                    .foregroundStyle(BrandTheme.textPrimary)
                Text(message)
                    .font(BrandTheme.captionFont(size: 12, weight: .regular))
                    .foregroundStyle(BrandTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 8)

            Button(action) {
                HapticManager.selection()
                onOpenPermissionsInfo()
            }
            .font(BrandTheme.captionFont(size: 12, weight: .bold))
            .foregroundStyle(BrandTheme.accentBlue)
        }
        .padding(14)
        .background(BrandTheme.surfaceGraphite)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(BrandTheme.cardBorder, lineWidth: 0.8)
        )
    }
}
