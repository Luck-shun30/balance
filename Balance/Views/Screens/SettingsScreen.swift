import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Public pages. The privacy policy must also be entered in App Store Connect.
enum MoietyLinks {
    static let privacy = URL(string: "https://moiety-site.vercel.app/privacy")!
    static let support = URL(string: "https://moiety-site.vercel.app/support")!
    /// Apple's standard licence, which covers every app that has no terms of its own.
    static let terms = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
}

public struct SettingsScreen: View {
    @EnvironmentObject private var store: AppDataStore
    @EnvironmentObject private var screenTimeService: ScreenTimeAuthorizationService

    public var onOpenAppClassification: () -> Void
    public var onOpenGoals: () -> Void
    public var onOpenManualAdjustments: () -> Void

    @State private var showDeleteAllConfirmation: Bool = false
    @State private var showWidgetPreviewSheet: Bool = ProcessInfo.processInfo.arguments.contains("--widget-preview")
    @State private var showScreenTimeSheet: Bool = false
    @State private var showOnboardingReplay: Bool = false

    public init(
        onOpenAppClassification: @escaping () -> Void,
        onOpenGoals: @escaping () -> Void,
        onOpenManualAdjustments: @escaping () -> Void
    ) {
        self.onOpenAppClassification = onOpenAppClassification
        self.onOpenGoals = onOpenGoals
        self.onOpenManualAdjustments = onOpenManualAdjustments
    }

    public var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: BrandTheme.spacingLG) {
                // 1. Access & Setup
                VStack(spacing: 1) {
                    settingsNavRow(
                        title: "Screen Time Access",
                        value: store.permissionState.shortLabel,
                        icon: "hourglass",
                        action: { showScreenTimeSheet = true }
                    )

                    Divider().overlay(BrandTheme.divider)

                    Button {
                        HapticManager.selection()
                        showOnboardingReplay = true
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(BrandTheme.textSecondary)
                                .frame(width: 28)

                            Text("Replay Interactive Onboarding")
                                .font(BrandTheme.displayFont(size: 15, weight: .semibold))
                                .foregroundStyle(BrandTheme.textPrimary)

                            Spacer()

                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(BrandTheme.textSecondary)
                        }
                        .padding(.vertical, 14)
                        .padding(.horizontal, 16)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PressStyle())
                }
                .telemetryCard(padding: 0, cornerRadius: 18)

                // 2. Data & Classification
                VStack(spacing: 1) {
                    settingsNavRow(
                        title: "App Classes",
                        value: "\(store.classifications.count) apps",
                        icon: "square.grid.2x2.fill",
                        action: onOpenAppClassification
                    )

                    Divider().overlay(BrandTheme.divider)

                    settingsNavRow(
                        title: "Daily Targets",
                        value: "\(store.goals.filter(\.isActive).count) active",
                        icon: "target",
                        action: onOpenGoals
                    )

                    Divider().overlay(BrandTheme.divider)

                    settingsNavRow(
                        title: "Manual Adjustments",
                        value: "\(store.activeAdjustments.count) records",
                        icon: "plus.forwardslash.minus",
                        action: onOpenManualAdjustments
                    )

                    Divider().overlay(BrandTheme.divider)

                    settingsNavRow(
                        title: "Widgets Preview",
                        value: "3 sizes",
                        icon: "rectangle.3.group.fill",
                        action: { showWidgetPreviewSheet = true }
                    )
                }
                .telemetryCard(padding: 0, cornerRadius: 18)

                // 3. System Preferences
                VStack(spacing: 14) {
                    HStack {
                        Image(systemName: "paintbrush.fill")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(BrandTheme.accentBlue)
                            .frame(width: 28)

                        Text("Appearance")
                            .font(BrandTheme.displayFont(size: 15, weight: .semibold))
                            .foregroundStyle(BrandTheme.textPrimary)

                        Spacer()

                        Picker("Theme", selection: Binding(
                            get: { store.preferences.appearance },
                            set: { newVal in
                                HapticManager.selection()
                                store.preferences.appearance = newVal
                                store.persistAndSync()
                            }
                        )) {
                            Text("Dark").tag(AppearancePreference.dark)
                            Text("Light").tag(AppearancePreference.light)
                            Text("Auto").tag(AppearancePreference.system)
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 170)
                    }

                    Divider().overlay(BrandTheme.divider)

                    Toggle(isOn: Binding(
                        get: { store.preferences.hapticsEnabled },
                        set: { newValue in
                            store.preferences.hapticsEnabled = newValue
                            HapticManager.isEnabled = newValue
                            store.persistAndSync()
                            if newValue {
                                HapticManager.rigidTick()
                            }
                        }
                    )) {
                        HStack(spacing: 12) {
                            Image(systemName: "waveform")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(BrandTheme.accentBlue)
                                .frame(width: 28)

                            Text("Tactile Haptics")
                                .font(BrandTheme.displayFont(size: 15, weight: .semibold))
                                .foregroundStyle(BrandTheme.textPrimary)
                        }
                    }
                    .tint(BrandTheme.accentBlue)
                }
                .telemetryCard(padding: 16, cornerRadius: 18)

                // 4. Privacy & Support
                VStack(spacing: 1) {
                    settingsLinkRow(title: "Privacy Policy", icon: "hand.raised.fill", url: MoietyLinks.privacy)
                    Divider().overlay(BrandTheme.divider)
                    settingsLinkRow(title: "Terms of Use", icon: "doc.text.fill", url: MoietyLinks.terms)
                    Divider().overlay(BrandTheme.divider)
                    settingsLinkRow(title: "Support", icon: "questionmark.circle.fill", url: MoietyLinks.support)
                }
                .telemetryCard(padding: 0, cornerRadius: 18)

                // 5. Data Reset
                Button(role: .destructive) {
                    HapticManager.mediumImpact()
                    showDeleteAllConfirmation = true
                } label: {
                    HStack {
                        Image(systemName: "trash.fill")
                            .font(.system(size: 14, weight: .bold))
                        Text("Reset Local Data")
                            .font(BrandTheme.displayFont(size: 14, weight: .bold))
                        Spacer()
                    }
                    .foregroundStyle(BrandTheme.alertRed)
                    .padding(16)
                }
                .buttonStyle(PressStyle())
                .telemetryCard(padding: 0, cornerRadius: 18)

            }
            .padding(.horizontal, BrandTheme.screenGutter)
        }
        .contentMargins(.bottom, BrandTheme.tabBarContentInset, for: .scrollContent)
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.large)
        .background(BrandTheme.canvasMidnight.ignoresSafeArea())
        .alert("Reset All Data?", isPresented: $showDeleteAllConfirmation) {
            Button("Reset", role: .destructive) {
                HapticManager.success()
                screenTimeService.clearSelections()
                store.deleteAllLocalData()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes your logged time, goals, app classes and chosen Screen Time apps from Moiety. It does not change Screen Time in iOS. You cannot undo this.")
        }
        .sheet(isPresented: $showWidgetPreviewSheet) {
            WidgetPreviewSheet()
                .environmentObject(store)
        }
        .sheet(isPresented: $showScreenTimeSheet) {
            ScreenTimeSetupView()
                .environmentObject(store)
                .environmentObject(screenTimeService)
        }
        .fullScreenCover(isPresented: $showOnboardingReplay) {
            OnboardingFlowView(isReplay: true, onDismiss: { showOnboardingReplay = false })
                .environmentObject(store)
                .environmentObject(screenTimeService)
        }
    }

    /// Opens a page on the Moiety website in the browser.
    private func settingsLinkRow(title: String, icon: String, url: URL) -> some View {
        Link(destination: url) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(BrandTheme.textSecondary)
                    .frame(width: 28)

                Text(title)
                    .font(BrandTheme.displayFont(size: 15, weight: .semibold))
                    .foregroundStyle(BrandTheme.textPrimary)

                Spacer()

                Image(systemName: "arrow.up.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(BrandTheme.textSecondary)
            }
            .padding(.vertical, 14)
            .padding(.horizontal, 16)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
    }

    private func settingsNavRow(title: String, value: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: {
            HapticManager.selection()
            action()
        }) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(BrandTheme.textSecondary)
                    .frame(width: 28)

                Text(title)
                    .font(BrandTheme.displayFont(size: 15, weight: .semibold))
                    .foregroundStyle(BrandTheme.textPrimary)

                Spacer()

                Text(value)
                    .font(BrandTheme.captionFont(size: 13, weight: .medium))
                    .foregroundStyle(BrandTheme.textSecondary)

                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(BrandTheme.textSecondary)
            }
            .padding(.vertical, 14)
            .padding(.horizontal, 16)
            // The empty middle of the row must react too.
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
    }
}
