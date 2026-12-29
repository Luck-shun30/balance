import SwiftUI
#if canImport(FamilyControls) && os(iOS)
import FamilyControls
#endif

/// Why access is needed and where the data goes, before anything asks for it.
struct OnboardingPrivacyStep: View {
    var body: some View {
        OnboardingScreen(title: "Private by design", subtitle: "Moiety needs Screen Time access to measure how long you use the apps you pick.") {
            VStack(spacing: 16) {
                OnboardingRow(icon: "lock.shield.fill", title: "Stays with Apple and you",
                              detail: "No account and no Moiety server. Your usage is worked out on your device.")
                    .stagedEntrance(1)
                Divider().overlay(BrandTheme.divider)
                OnboardingRow(icon: "eye.slash.fill", title: "Time only, no content",
                              detail: "Never your messages, pages or what you type.")
                    .stagedEntrance(2)
                Divider().overlay(BrandTheme.divider)
                OnboardingRow(icon: "key.fill", title: "Apps stay anonymous",
                              detail: "Apple hands Moiety coded tokens in place of your app list.")
                    .stagedEntrance(3)
                Divider().overlay(BrandTheme.divider)
                OnboardingRow(icon: "gearshape.fill", title: "You can turn it off",
                              detail: "Revoke access in iPhone Settings whenever you like.")
                    .stagedEntrance(4)
            }
            .padding(16)
            .onboardingCard()
        }
    }
}

/// The permission ask. iOS shows the only prompt; this page never imitates it.
struct OnboardingPermissionStep: View {
    @EnvironmentObject private var store: AppDataStore
    @EnvironmentObject private var screenTimeService: ScreenTimeAuthorizationService
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let state = store.permissionState
        let isAuth = state == .authorized
        let hasFailed = !isAuth && state != .notDetermined
        let statusColor = isAuth ? BrandTheme.workGreen : (hasFailed ? BrandTheme.alertRed : BrandTheme.accentBlue)

        OnboardingScreen(
            title: isAuth ? "Screen Time connected" : "Connect Screen Time",
            subtitle: isAuth ? "Next, choose the apps that count as Work and Relax." : screenTimeService.accessMessage(for: state)
        ) {
            Text(state.shortLabel.uppercased())
                .font(BrandTheme.telemetryFont(size: 11, weight: .bold))
                .tracking(1.0)
                .foregroundStyle(statusColor)
                .padding(.horizontal, 14)
                .padding(.vertical, 5)
                .background(Capsule().fill(BrandTheme.surfaceGraphite))
                .overlay(Capsule().strokeBorder(statusColor.opacity(0.4), lineWidth: 0.8))
                .stagedEntrance(1)

            Spacer(minLength: 0)

            ZStack {
                Circle()
                    .fill(RadialGradient(colors: [statusColor.opacity(0.3), .clear], center: .center, startRadius: 16, endRadius: 85))
                    .frame(width: 160, height: 160)
                Circle()
                    .fill(.ultraThinMaterial)
                    .frame(width: 110, height: 110)
                    .overlay(Circle().strokeBorder(statusColor.opacity(0.5), lineWidth: 1.5))
                Image(systemName: isAuth ? "checkmark.shield.fill" : (hasFailed ? "xmark.shield.fill" : "hourglass"))
                    .font(.system(size: 44, weight: .semibold))
                    .foregroundStyle(statusColor)
                    .contentTransition(reduceMotion ? .opacity : .symbolEffect(.replace))
            }
            .accessibilityHidden(true)
            .stagedEntrance(2)

            Spacer(minLength: 0)

            if !isAuth {
                Text("Access is optional. Without it, you can still log your time by hand.")
                    .font(BrandTheme.captionFont(size: 12))
                    .foregroundStyle(BrandTheme.textSecondary)
                    .multilineTextAlignment(.center)

                Button {
                    HapticManager.mediumImpact()
                    Task {
                        await screenTimeService.requestIndividualAuthorization(store: store)
                        if store.permissionState == .authorized { HapticManager.success() } else { HapticManager.warning() }
                    }
                } label: {
                    HStack(spacing: 10) {
                        if screenTimeService.isRequestingAuthorization {
                            ProgressView().tint(BalanceDesign.onAction)
                        }
                        Text(hasFailed ? "TRY AGAIN" : "ASK FOR ACCESS")
                            .font(BrandTheme.displayFont(size: 14, weight: .bold))
                            .tracking(0.5)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .foregroundStyle(BalanceDesign.onAction)
                    .background(Capsule().fill(BrandTheme.accentBlue))
                }
                .buttonStyle(PressStyle())
                .disabled(screenTimeService.isRequestingAuthorization)
                .stagedEntrance(3)
            }
        }
    }
}

/// Real app selection with Apple’s picker, once for Work and once for Relax.
struct OnboardingAppsStep: View {
    let bucket: OnboardingBucket
    let onSetUpAccess: () -> Void

    @EnvironmentObject private var store: AppDataStore
    @EnvironmentObject private var screenTimeService: ScreenTimeAuthorizationService
    #if canImport(FamilyControls) && os(iOS)
    @State private var showPicker = false
    #endif

    private var isWork: Bool { bucket == .work }
    private var color: Color { isWork ? BrandTheme.workGreen : BrandTheme.alertRed }

    static func selected(_ bucket: OnboardingBucket, in store: AppDataStore) -> [AppClassification] {
        let wanted: AppCategoryClass = bucket == .work ? .work : .relax
        return store.classifications.filter {
            $0.classification == wanted && ($0.isSystemToken || $0.stableTokenID.hasPrefix("token.fc."))
        }
    }

    var body: some View {
        let items = Self.selected(bucket, in: store)

        OnboardingScreen(
            title: isWork ? "Select Work Apps" : "Select Relax Apps",
            subtitle: isWork ? "Apps and sites that count as focused work." : "Feeds, streaming, games and sites that count as downtime."
        ) {
            if store.permissionState == .authorized {
                pickerButton(count: items.count).stagedEntrance(1)
                if items.isEmpty {
                    notice(icon: isWork ? "briefcase.fill" : "cup.and.saucer.fill",
                           title: "No \(bucket.rawValue) apps selected yet",
                           detail: "You can also do this later.")
                        .stagedEntrance(2)
                } else {
                    LazyVStack(spacing: 8) {
                        ForEach(items) { row($0) }
                    }
                }
            } else {
                notice(icon: "lock.fill", title: "Screen Time access is off",
                       detail: "Apple’s app list needs it. Skip for now and add apps later.")
                    .stagedEntrance(1)
                OnboardingChipButton(title: "Set up access", icon: "lock.open.fill", action: onSetUpAccess)
                    .stagedEntrance(2)
            }
        }
    }

    @ViewBuilder
    private func pickerButton(count: Int) -> some View {
        #if canImport(FamilyControls) && os(iOS)
        let selection = isWork ? $screenTimeService.workSelection : $screenTimeService.relaxSelection
        let verb = count == 0 ? "CHOOSE" : "EDIT"
        Button {
            HapticManager.mediumImpact()
            showPicker = true
        } label: {
            Label(count == 0 ? "\(verb) \(bucket.rawValue.uppercased()) APPS & SITES" : "\(verb) \(bucket.rawValue.uppercased()) APPS (\(count))",
                  systemImage: "plus.app.fill")
                .font(BrandTheme.displayFont(size: 14, weight: .bold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .foregroundStyle(isWork ? BalanceDesign.onAction : Color.white)
                .background(Capsule().fill(color))
        }
        .buttonStyle(PressStyle())
        .familyActivityPicker(isPresented: $showPicker, selection: selection)
        .onChange(of: selection.wrappedValue) { _, _ in
            screenTimeService.saveSelectionsAndSyncTokens(into: store)
            HapticManager.onboardingSnap()
        }
        #endif
    }

    private func notice(icon: String, title: String, detail: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 32))
                .foregroundStyle(color.opacity(0.7))
                .accessibilityHidden(true)
            Text(title)
                .font(BrandTheme.displayFont(size: 15, weight: .semibold))
                .foregroundStyle(BrandTheme.textPrimary)
            Text(detail)
                .font(BrandTheme.captionFont(size: 12))
                .foregroundStyle(BrandTheme.textSecondary)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
        .padding(.horizontal, 16)
        .onboardingCard()
    }

    private func row(_ item: AppClassification) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                SystemTokenRowLabel(tokenID: item.stableTokenID, fallbackName: item.displayName,
                                    fallbackSymbol: item.symbolName, tintColor: color)
                HStack(spacing: 5) {
                    Label(item.deviceBadge.uppercased(), systemImage: item.deviceIcon)
                        .foregroundStyle(BrandTheme.textSecondary)
                    Text(bucket.rawValue.uppercased())
                        .foregroundStyle(color)
                }
                .font(BrandTheme.telemetryFont(size: 9, weight: .bold))
            }
            Spacer()
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(color)
        }
        .padding(12)
        .onboardingCard(border: color.opacity(0.35))
    }
}

/// Including a Mac or iPad through Apple’s Share Across Devices.
struct OnboardingDevicesStep: View {
    @State private var includeMac = false
    @State private var includeiPad = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var total: Int { 130 + (includeMac ? 240 : 0) + (includeiPad ? 45 : 0) }

    var body: some View {
        OnboardingScreen(title: "Mac or iPad too?", subtitle: "Apple can share Screen Time between devices on the same Apple Account. Tap to see the difference.") {
            ExampleBadge().stagedEntrance(1)

            VStack(spacing: 12) {
                Text(DurationFormatting.shortHoursMinutes(minutes: total))
                    .font(BrandTheme.roundedMetricFont(size: 44, weight: .heavy))
                    .foregroundStyle(BrandTheme.textPrimary)
                    .contentTransition(.numericText())
                    .accessibilityLabel("Example total \(DurationFormatting.shortHoursMinutes(minutes: total))")
                ViewThatFits {
                    HStack(spacing: 10) { chips }
                    VStack(spacing: 10) { chips }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity)
            .onboardingCard()
            .stagedEntrance(2)

            VStack(spacing: 14) {
                OnboardingRow(icon: "iphone", title: "On iPhone and iPad",
                              detail: "Settings → Screen Time → turn on Share Across Devices.")
                Divider().overlay(BrandTheme.divider)
                OnboardingRow(icon: "laptopcomputer", title: "On Mac",
                              detail: "System Settings → Screen Time → turn on Share across devices.")
            }
            .padding(16)
            .onboardingCard()
            .stagedEntrance(3)
        }
    }

    @ViewBuilder
    private var chips: some View {
        OnboardingChipButton(title: "iPhone", icon: "iphone", isSelected: true) { HapticManager.selection() }
        OnboardingChipButton(title: "Mac", icon: "laptopcomputer", isSelected: includeMac) { toggle($includeMac) }
        OnboardingChipButton(title: "iPad", icon: "ipad", isSelected: includeiPad) { toggle($includeiPad) }
    }

    private func toggle(_ value: Binding<Bool>) {
        HapticManager.onboardingSnap()
        withAnimation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.8)) {
            value.wrappedValue.toggle()
        }
    }
}
