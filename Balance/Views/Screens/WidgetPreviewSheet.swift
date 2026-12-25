import SwiftUI

public struct WidgetPreviewSheet: View {
    @EnvironmentObject private var store: AppDataStore
    @Environment(\.dismiss) private var dismiss

    @State private var selectedSize: WidgetSize = .small
    /// Loaded once when the sheet opens, not decoded on every body pass.
    @State private var snapshot: WidgetSnapshot = .empty

    public enum WidgetSize: String, CaseIterable, Identifiable {
        case small = "Small"
        case medium = "Medium"
        case large = "Large"

        public var id: String { rawValue }

        public var symbol: String {
            switch self {
            case .small: return "square.fill"
            case .medium: return "rectangle.fill"
            case .large: return "square.inset.filled"
            }
        }
    }

    public init() {
        if ProcessInfo.processInfo.arguments.contains("--widget-large") {
            _selectedSize = State(initialValue: .large)
        } else if ProcessInfo.processInfo.arguments.contains("--widget-medium") {
            _selectedSize = State(initialValue: .medium)
        }
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                BrandTheme.canvasMidnight.ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: BrandTheme.spacingXL) {
                        // Header info
                        VStack(spacing: 6) {
                            Text("Home Screen Widgets")
                                .font(BrandTheme.displayFont(size: 26, weight: .bold))
                                .foregroundStyle(BrandTheme.textPrimary)

                            Text("Keep your daily focus and rest rhythm at a glance.")
                                .font(BrandTheme.captionFont(size: 13, weight: .regular))
                                .foregroundStyle(BrandTheme.textSecondary)

                            if store.preferences.activeDataSource == .liveScreenTime {
                                Text("While Balance is closed, iOS sends widgets Screen Time in steps, so they show approximate totals. App splits and time on other devices may be missing. Open Balance for the full report.")
                                    .font(BrandTheme.captionFont(size: 12, weight: .regular))
                                    .foregroundStyle(BrandTheme.textSecondary)
                                    .multilineTextAlignment(.center)
                            }
                        }
                        .padding(.top, 8)

                        // Centered Live Widget Preview Container
                        VStack {
                            ZStack {
                                switch selectedSize {
                                case .small:
                                    WorkRelaxSmallWidgetView(snapshot: snapshot)
                                        .frame(width: 160, height: 160)
                                        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                                        .shadow(color: Color.black.opacity(0.12), radius: 12, x: 0, y: 4)
                                        .transition(.scale(scale: 0.9).combined(with: .opacity))
                                case .medium:
                                    WorkRelaxMediumWidgetView(snapshot: snapshot)
                                        .frame(width: 320, height: 160)
                                        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                                        .shadow(color: Color.black.opacity(0.12), radius: 12, x: 0, y: 4)
                                        .transition(.scale(scale: 0.9).combined(with: .opacity))
                                case .large:
                                    WorkRelaxLargeWidgetView(snapshot: snapshot)
                                        .frame(width: 320, height: 320)
                                        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                                        .shadow(color: Color.black.opacity(0.12), radius: 12, x: 0, y: 4)
                                        .transition(.scale(scale: 0.9).combined(with: .opacity))
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: selectedSize == .large ? 330 : 170)
                            .animation(.spring(response: 0.35, dampingFraction: 0.78), value: selectedSize)
                        }
                        .padding(.horizontal, 4)

                        // Circular Size Selector (Directly inspired by inspiration image copy 5)
                        HStack(spacing: 24) {
                            ForEach(WidgetSize.allCases) { size in
                                let isSelected = (selectedSize == size)
                                Button {
                                    withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                                        selectedSize = size
                                    }
                                    store.triggerHaptic(.selection)
                                } label: {
                                    VStack(spacing: 8) {
                                        ZStack {
                                            Circle()
                                                .fill(isSelected ? BrandTheme.raisedSurface : BrandTheme.surfaceGraphite)
                                                .frame(width: 60, height: 60)

                                            Circle()
                                                .strokeBorder(
                                                    isSelected ? BrandTheme.workGreen : BrandTheme.divider,
                                                    lineWidth: isSelected ? 2 : 1
                                                )
                                                .frame(width: 60, height: 60)

                                            Image(systemName: size.symbol)
                                                .font(.system(size: 20, weight: .semibold))
                                                .foregroundStyle(isSelected ? BrandTheme.workGreen : BrandTheme.textSecondary)
                                        }

                                        Text(size.rawValue.uppercased())
                                            .font(BrandTheme.captionFont(size: 11, weight: isSelected ? .bold : .semibold))
                                            .tracking(0.8)
                                            .foregroundStyle(isSelected ? BrandTheme.textPrimary : BrandTheme.textSecondary)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 8)

                        // How to Add to Home Screen Instructions Card
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(spacing: 8) {
                                Image(systemName: "plus.app.fill")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(BrandTheme.workGreen)
                                Text("Adding to Your Home Screen")
                                    .font(BrandTheme.captionFont(size: 14, weight: .bold))
                                    .foregroundStyle(BrandTheme.textPrimary)
                            }

                            VStack(alignment: .leading, spacing: 8) {
                                stepInstructionRow(number: "1", text: "Touch and hold an empty space on your Home Screen until the apps jiggle.")
                                stepInstructionRow(number: "2", text: "Tap the + button in the top-left corner.")
                                stepInstructionRow(number: "3", text: "Search for Balance and select Small, Medium, or Large.")
                            }
                        }
                        .graphiteCard(padding: 18, cornerRadius: 20)

                        Spacer(minLength: 32)
                    }
                    .padding(.horizontal, BrandTheme.screenGutter)
                    .padding(.vertical, BrandTheme.spacingMD)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .task {
                // Same snapshot the Home Screen widget reads, so both show one ratio.
                snapshot = WidgetBridgeStore.loadSnapshot()
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                    .font(BrandTheme.captionFont(size: 14, weight: .bold))
                    .foregroundStyle(BrandTheme.workGreen)
                }
            }
        }
    }

    private func stepInstructionRow(number: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(number)
                .font(BrandTheme.captionFont(size: 11, weight: .bold))
                .foregroundStyle(BrandTheme.workGreen)
                .frame(width: 20, height: 20)
                .background(Circle().fill(BrandTheme.raisedSurface))

            Text(text)
                .font(BrandTheme.captionFont(size: 12, weight: .regular))
                .foregroundStyle(BrandTheme.textSecondary)
                .lineSpacing(2)
        }
    }
}
