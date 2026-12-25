import SwiftUI

// MARK: - Settings / Onboarding widget previews
//
// These wrap the same face views the Home Screen widget extension renders
// (`BalanceWidgetSmallFace`, `BalanceWidgetMediumFace`, `BalanceWidgetLargeFace`
// in SharedKit), so the preview can never drift away from the real widget.

extension WidgetSnapshot {
    func widgetFace(privacyOverride: WidgetPrivacyMode? = nil) -> WidgetFaceData {
        let privacy = privacyOverride ?? privacyMode
        return WidgetFaceData(
            ratioText: ratioFormatted,
            dateLabel: todayDateLabel,
            workMinutes: workMinutes,
            relaxMinutes: relaxMinutes,
            unclassifiedMinutes: unclassifiedMinutes,
            goalHeadline: goalHeadline,
            goalDetail: goalDetail,
            isOverGoalWarning: isOverGoalWarning,
            isStale: showsStaleBadge,
            lastUpdatedAt: lastUpdatedAt,
            scopeLabel: WidgetFaceData.scopeLabel(dataSource: dataSource.rawValue),
            hidesValues: privacy == .hiddenValues,
            hourly: hourlySplits.map {
                WidgetFaceSplit(id: $0.id, label: $0.label, workMinutes: $0.workMinutes, relaxMinutes: $0.relaxMinutes)
            },
            sevenDay: sevenDaySplits.map {
                WidgetFaceSplit(id: $0.id, label: $0.label, workMinutes: $0.workMinutes, relaxMinutes: $0.relaxMinutes)
            }
        )
    }
}

public struct WorkRelaxSmallWidgetView: View {
    public let snapshot: WidgetSnapshot
    public var privacyOverride: WidgetPrivacyMode?

    public init(snapshot: WidgetSnapshot, privacyOverride: WidgetPrivacyMode? = nil) {
        self.snapshot = snapshot
        self.privacyOverride = privacyOverride
    }

    public var body: some View {
        BalanceWidgetSmallFace(face: snapshot.widgetFace(privacyOverride: privacyOverride))
            .background(BalanceWidgetFaceTheme.background)
    }
}

public struct WorkRelaxMediumWidgetView: View {
    public let snapshot: WidgetSnapshot
    public var privacyOverride: WidgetPrivacyMode?
    public var rangeOverride: WidgetRangePreference?

    public init(
        snapshot: WidgetSnapshot,
        privacyOverride: WidgetPrivacyMode? = nil,
        rangeOverride: WidgetRangePreference? = nil
    ) {
        self.snapshot = snapshot
        self.privacyOverride = privacyOverride
        self.rangeOverride = rangeOverride
    }

    public var body: some View {
        BalanceWidgetMediumFace(face: snapshot.widgetFace(privacyOverride: privacyOverride))
            .background(BalanceWidgetFaceTheme.background)
    }
}

public struct WorkRelaxLargeWidgetView: View {
    public let snapshot: WidgetSnapshot
    public var privacyOverride: WidgetPrivacyMode?

    public init(snapshot: WidgetSnapshot, privacyOverride: WidgetPrivacyMode? = nil) {
        self.snapshot = snapshot
        self.privacyOverride = privacyOverride
    }

    public var body: some View {
        BalanceWidgetLargeFace(face: snapshot.widgetFace(privacyOverride: privacyOverride))
            .background(BalanceWidgetFaceTheme.background)
    }
}
