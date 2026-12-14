import Foundation

public enum SampleDataGenerator {
    public static func defaultAppClassifications(referenceDate: Date = Date()) -> [AppClassification] {
        [
            // Top Work Apps & Websites
            AppClassification(
                stableTokenID: "com.apple.dt.Xcode",
                classification: .work,
                editedAt: referenceDate,
                displayName: "Xcode",
                categoryName: "Developer Tools",
                symbolName: "hammer.fill",
                deviceName: "iPhone",
                deviceIcon: "iphone"
            ),
            AppClassification(
                stableTokenID: "web.github.com",
                classification: .work,
                editedAt: referenceDate,
                displayName: "github.com",
                categoryName: "Code Repository",
                symbolName: "chevron.left.forwardslash.chevron.right",
                deviceName: "Web",
                deviceIcon: "globe"
            ),
            AppClassification(
                stableTokenID: "com.tinyspeck.slackmacgap",
                classification: .work,
                editedAt: referenceDate,
                displayName: "Slack",
                categoryName: "Team Chat",
                symbolName: "message.fill",
                deviceName: "iPhone",
                deviceIcon: "iphone"
            ),
            AppClassification(
                stableTokenID: "com.microsoft.VSCode",
                classification: .work,
                editedAt: referenceDate,
                displayName: "VS Code",
                categoryName: "Code Editor",
                symbolName: "curlybraces",
                deviceName: "iPhone",
                deviceIcon: "iphone"
            ),
            AppClassification(
                stableTokenID: "com.apple.Terminal",
                classification: .work,
                editedAt: referenceDate,
                displayName: "Terminal",
                categoryName: "Shell",
                symbolName: "apple.terminal",
                deviceName: "iPhone",
                deviceIcon: "iphone"
            ),
            AppClassification(
                stableTokenID: "web.chatgpt.com",
                classification: .work,
                editedAt: referenceDate,
                displayName: "chatgpt.com",
                categoryName: "AI Research",
                symbolName: "sparkles",
                deviceName: "Web",
                deviceIcon: "globe"
            ),
            AppClassification(
                stableTokenID: "com.figma.Desktop",
                classification: .work,
                editedAt: referenceDate,
                displayName: "Figma",
                categoryName: "Product Design",
                symbolName: "pencil.and.outline",
                deviceName: "iPhone",
                deviceIcon: "iphone"
            ),
            AppClassification(
                stableTokenID: "notion.id",
                classification: .work,
                editedAt: referenceDate,
                displayName: "Notion",
                categoryName: "Workspace & Notes",
                symbolName: "doc.text.fill",
                deviceName: "iPhone",
                deviceIcon: "iphone"
            ),
            AppClassification(
                stableTokenID: "web.google.docs",
                classification: .work,
                editedAt: referenceDate,
                displayName: "docs.google.com",
                categoryName: "Documents",
                symbolName: "doc.plaintext.fill",
                deviceName: "Web",
                deviceIcon: "globe"
            ),
            AppClassification(
                stableTokenID: "com.apple.mobilemail",
                classification: .work,
                editedAt: referenceDate,
                displayName: "Mail",
                categoryName: "Email",
                symbolName: "envelope.fill",
                deviceName: "iPhone",
                deviceIcon: "iphone"
            ),

            // Top Relax Apps & Websites
            AppClassification(
                stableTokenID: "com.google.ios.youtube",
                classification: .relax,
                editedAt: referenceDate,
                displayName: "YouTube",
                categoryName: "Video Streaming",
                symbolName: "play.rectangle.fill",
                deviceName: "iPhone",
                deviceIcon: "iphone"
            ),
            AppClassification(
                stableTokenID: "web.youtube.com",
                classification: .relax,
                editedAt: referenceDate,
                displayName: "youtube.com",
                categoryName: "Web Video",
                symbolName: "play.circle.fill",
                deviceName: "Web",
                deviceIcon: "globe"
            ),
            AppClassification(
                stableTokenID: "com.burbn.instagram",
                classification: .relax,
                editedAt: referenceDate,
                displayName: "Instagram",
                categoryName: "Social Media",
                symbolName: "camera.fill",
                deviceName: "iPhone",
                deviceIcon: "iphone"
            ),
            AppClassification(
                stableTokenID: "web.reddit.com",
                classification: .relax,
                editedAt: referenceDate,
                displayName: "reddit.com",
                categoryName: "Community",
                symbolName: "bubble.left.and.text.bubble.right.fill",
                deviceName: "Web",
                deviceIcon: "globe"
            ),
            AppClassification(
                stableTokenID: "com.apple.mobilesafari",
                classification: .relax,
                editedAt: referenceDate,
                displayName: "Safari",
                categoryName: "Web Browsing",
                symbolName: "safari.fill",
                deviceName: "iPhone",
                deviceIcon: "iphone"
            ),
            AppClassification(
                stableTokenID: "com.spotify.client",
                classification: .relax,
                editedAt: referenceDate,
                displayName: "Spotify",
                categoryName: "Music",
                symbolName: "waveform",
                deviceName: "iPhone",
                deviceIcon: "iphone"
            ),
            AppClassification(
                stableTokenID: "com.netflix.Netflix",
                classification: .relax,
                editedAt: referenceDate,
                displayName: "Netflix",
                categoryName: "Entertainment",
                symbolName: "popcorn.fill",
                deviceName: "iPhone",
                deviceIcon: "iphone"
            ),
            AppClassification(
                stableTokenID: "com.atebits.Tweetie2",
                classification: .relax,
                editedAt: referenceDate,
                displayName: "X (Twitter)",
                categoryName: "Social",
                symbolName: "bubble.middle.bottom.fill",
                deviceName: "iPhone",
                deviceIcon: "iphone"
            ),
            AppClassification(
                stableTokenID: "com.zhiliaoapp.musically",
                classification: .relax,
                editedAt: referenceDate,
                displayName: "TikTok",
                categoryName: "Short Video",
                symbolName: "music.note",
                deviceName: "iPhone",
                deviceIcon: "iphone"
            ),
            AppClassification(
                stableTokenID: "com.apple.iBooks",
                classification: .relax,
                editedAt: referenceDate,
                displayName: "Apple Books",
                categoryName: "Reading",
                symbolName: "book.fill",
                deviceName: "iPhone",
                deviceIcon: "iphone"
            ),

            // Communication / Unclassified
            AppClassification(
                stableTokenID: "com.apple.MobileSMS",
                classification: .unclassified,
                editedAt: referenceDate,
                displayName: "Messages",
                categoryName: "Communication",
                symbolName: "message.fill",
                deviceName: "iPhone",
                deviceIcon: "iphone"
            ),

            // Utilities / Excluded
            AppClassification(
                stableTokenID: "com.apple.Maps",
                classification: .excluded,
                editedAt: referenceDate,
                displayName: "Maps",
                categoryName: "Navigation",
                symbolName: "map.fill",
                deviceName: "iPhone",
                deviceIcon: "iphone"
            )
        ]
    }

    public static func defaultGoals(referenceDate: Date = Date()) -> [Goal] {
        [
            Goal(
                id: UUID(uuidString: "11111111-2222-3333-4444-555555555501") ?? UUID(),
                type: .dailyWorkTarget,
                targetMinutes: 186, // 144m + 42m remaining = 186m (matches Appendix A copy!)
                minRatio: 1.5,
                maxRatio: 3.0,
                period: .daily,
                effectiveFrom: referenceDate,
                pausedAt: nil,
                updatedAt: referenceDate
            ),
            Goal(
                id: UUID(uuidString: "11111111-2222-3333-4444-555555555502") ?? UUID(),
                type: .dailyRelaxCeiling,
                targetMinutes: 90,
                minRatio: 1.5,
                maxRatio: 3.0,
                period: .daily,
                effectiveFrom: referenceDate,
                pausedAt: nil,
                updatedAt: referenceDate
            ),
            Goal(
                id: UUID(uuidString: "11111111-2222-3333-4444-555555555503") ?? UUID(),
                type: .workToRelaxRatioRange,
                targetMinutes: 120,
                minRatio: 1.5,
                maxRatio: 3.0,
                period: .daily,
                effectiveFrom: referenceDate,
                pausedAt: nil,
                updatedAt: referenceDate
            )
        ]
    }

    public static func sampleManualAdjustments(calendar: Calendar, now: Date = Date()) -> [ManualAdjustment] {
        let todayKey = LocalCalendarDay(date: now, calendar: calendar)
        let yesterdayDate = calendar.date(byAdding: .day, value: -1, to: now) ?? now
        let yesterdayKey = LocalCalendarDay(date: yesterdayDate, calendar: calendar)

        return [
            ManualAdjustment(
                id: UUID(uuidString: "AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEE0001") ?? UUID(),
                localDate: todayKey,
                classification: .work,
                signedDurationSeconds: 15 * 60, // +15m work
                reason: "Reviewed printed product specification & notebook sketches offline",
                createdAt: now.addingTimeInterval(-3600),
                updatedAt: now.addingTimeInterval(-3600)
            ),
            ManualAdjustment(
                id: UUID(uuidString: "AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEE0002") ?? UUID(),
                localDate: todayKey,
                classification: .relax,
                signedDurationSeconds: -6 * 60, // -6m relax
                reason: "YouTube technical WWDC session was work research",
                createdAt: now.addingTimeInterval(-1800),
                updatedAt: now.addingTimeInterval(-1800)
            ),
            ManualAdjustment(
                id: UUID(uuidString: "AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEE0003") ?? UUID(),
                localDate: yesterdayKey,
                classification: .work,
                signedDurationSeconds: 20 * 60,
                reason: "Whiteboard architecture session away from phone",
                createdAt: now.addingTimeInterval(-86400),
                updatedAt: now.addingTimeInterval(-86400)
            )
        ]
    }

    /// Generates deterministic sample `UsageBucket` records across Today (hourly) and the past 400 days.
    /// Today's raw source + sample adjustments yield exactly:
    /// - Raw Work: 129m + 15m manual adjustment = 144m Adjusted Work (2h 24m)
    /// - Raw Relax: 66m - 6m manual adjustment = 60m Adjusted Relax (1h 0m)
    /// - Ratio: 144 / 60 = 2.4 : 1 (matches Section 01 Terminology & Appendix A!)
    /// - Unclassified: 36m (matches Appendix A: "36 minutes are in apps you have not classified.")
    public static func sampleUsageBuckets(calendar: Calendar, now: Date = Date()) -> [UsageBucket] {
        var buckets: [UsageBucket] = []
        let todayStart = calendar.startOfDay(for: now)

        // 1. Intraday buckets for Today:
        // Total Raw Work = 129m (7740s)
        // Total Raw Relax = 66m (3960s)
        // Total Unclassified = 36m (2160s)
        // Total Excluded = 12m (720s)
        let todaySchedule: [(hour: Int, token: String, minutes: Int)] = [
            (8, "web.github.com", 18),
            (8, "com.tinyspeck.slackmacgap", 12),
            (9, "notion.id", 28),
            (9, "com.apple.mobilesafari", 12),
            (10, "com.apple.dt.Xcode", 32),
            (11, "com.figma.Desktop", 21),
            (12, "com.google.ios.youtube", 22),
            (12, "web.reddit.com", 14),
            (13, "com.apple.MobileSMS", 14),
            (14, "web.chatgpt.com", 18),
            (15, "com.apple.iBooks", 10),
            (16, "com.apple.Maps", 12),
            (18, "com.burbn.instagram", 18),
            (20, "com.spotify.client", 12)
        ]

        for (idx, item) in todaySchedule.enumerated() {
            let tokenFixed = item.token
            if let hourStart = calendar.date(byAdding: .hour, value: item.hour, to: todayStart) {
                let end = hourStart.addingTimeInterval(TimeInterval(item.minutes * 60))
                buckets.append(
                    UsageBucket(
                        id: UUID(uuidString: String(format: "00000000-0000-0000-0001-%012d", idx + 1)) ?? UUID(),
                        intervalStart: hourStart,
                        intervalEnd: end,
                        sourceDurationSeconds: item.minutes * 60,
                        appTokenID: tokenFixed,
                        categoryID: nil,
                        sourceType: .sampleSeed,
                        lastObservedAt: now
                    )
                )
            }
        }

        // 2. Historical daily buckets for past 400 days (days -1 down to -400)
        let workTokens = ["com.apple.dt.Xcode", "web.github.com", "com.tinyspeck.slackmacgap", "com.figma.Desktop", "notion.id", "web.chatgpt.com"]
        let relaxTokens = ["com.google.ios.youtube", "web.reddit.com", "com.burbn.instagram", "com.spotify.client", "com.netflix.Netflix"]
        let unclassifiedTokens = ["com.apple.mobilesafari", "com.apple.iBooks", "com.apple.MobileSMS"]

        for dayOffset in 1...400 {
            guard let dayStart = calendar.date(byAdding: .day, value: -dayOffset, to: todayStart) else { continue }
            let weekday = calendar.component(.weekday, from: dayStart)
            let isWeekend = (weekday == 1 || weekday == 7)

            // Deterministic seasonal + weekday wave so 30-day and 1-year charts look authentic
            let wave = Int((sin(Double(dayOffset) * 0.19) * 22.0).rounded())
            let workTotalMinutes = isWeekend
                ? max(35, 72 + wave)
                : max(75, 132 + wave - (dayOffset > 30 && dayOffset <= 60 ? 14 : 0))
            let relaxTotalMinutes = isWeekend
                ? max(50, 96 - wave / 2)
                : max(35, 64 - wave / 3 + (dayOffset > 30 && dayOffset <= 60 ? 10 : 0))
            let unclassMinutes = max(8, 20 + (dayOffset % 15))

            // Distribute work across hours (9, 11, 14, 16)
            let workAppA = workTokens[dayOffset % workTokens.count]
            let workAppB = workTokens[(dayOffset + 2) % workTokens.count]
            let w1 = (workTotalMinutes * 35) / 100
            let w2 = (workTotalMinutes * 30) / 100
            let w3 = (workTotalMinutes * 20) / 100
            let w4 = max(5, workTotalMinutes - (w1 + w2 + w3))

            let workSchedule: [(hour: Int, token: String, mins: Int)] = [
                (9, workAppA, w1),
                (11, workAppB, w2),
                (14, workAppA, w3),
                (16, workAppB, w4)
            ]

            for (wIdx, item) in workSchedule.enumerated() {
                if item.mins > 0, let start = calendar.date(byAdding: .hour, value: item.hour, to: dayStart) {
                    buckets.append(
                        UsageBucket(
                            id: UUID(uuidString: String(format: "00000000-0000-0002-%04d-00000000000%d", dayOffset, wIdx + 1)) ?? UUID(),
                            intervalStart: start,
                            intervalEnd: start.addingTimeInterval(TimeInterval(item.mins * 60)),
                            sourceDurationSeconds: item.mins * 60,
                            appTokenID: item.token,
                            sourceType: .sampleSeed,
                            lastObservedAt: start
                        )
                    )
                }
            }

            // Distribute relax across hours (12, 19, 21)
            let relaxAppA = relaxTokens[dayOffset % relaxTokens.count]
            let relaxAppB = relaxTokens[(dayOffset + 1) % relaxTokens.count]
            let r1 = (relaxTotalMinutes * 35) / 100
            let r2 = (relaxTotalMinutes * 40) / 100
            let r3 = max(5, relaxTotalMinutes - (r1 + r2))

            let relaxSchedule: [(hour: Int, token: String, mins: Int)] = [
                (12, relaxAppA, r1),
                (19, relaxAppB, r2),
                (21, relaxAppA, r3)
            ]

            for (rIdx, item) in relaxSchedule.enumerated() {
                if item.mins > 0, let start = calendar.date(byAdding: .hour, value: item.hour, to: dayStart) {
                    buckets.append(
                        UsageBucket(
                            id: UUID(uuidString: String(format: "00000000-0000-0003-%04d-00000000000%d", dayOffset, rIdx + 1)) ?? UUID(),
                            intervalStart: start,
                            intervalEnd: start.addingTimeInterval(TimeInterval(item.mins * 60)),
                            sourceDurationSeconds: item.mins * 60,
                            appTokenID: item.token,
                            sourceType: .sampleSeed,
                            lastObservedAt: start
                        )
                    )
                }
            }

            // Unclassified app
            let unclassApp = unclassifiedTokens[dayOffset % unclassifiedTokens.count]
            if let startUnclass = calendar.date(byAdding: .hour, value: 13, to: dayStart) {
                buckets.append(
                    UsageBucket(
                        id: UUID(uuidString: String(format: "00000000-0000-0004-%04d-000000000001", dayOffset)) ?? UUID(),
                        intervalStart: startUnclass,
                        intervalEnd: startUnclass.addingTimeInterval(TimeInterval(unclassMinutes * 60)),
                        sourceDurationSeconds: unclassMinutes * 60,
                        appTokenID: unclassApp,
                        sourceType: .sampleSeed,
                        lastObservedAt: startUnclass
                    )
                )
            }
        }

        return buckets
    }
}
