import Foundation

public enum SampleDataGenerator {
    public static func defaultAppClassifications(referenceDate: Date = Date()) -> [AppClassification] {
        [
            AppClassification(
                stableTokenID: "token.app.code_editor",
                classification: .work,
                editedAt: referenceDate,
                displayName: "Code & Terminal",
                categoryName: "Developer Tools",
                symbolName: "chevron.left.forwardslash.chevron.right"
            ),
            AppClassification(
                stableTokenID: "token.app.task_tracker",
                classification: .work,
                editedAt: referenceDate,
                displayName: "Project Planner",
                categoryName: "Productivity",
                symbolName: "checklist"
            ),
            AppClassification(
                stableTokenID: "token.app.documents",
                classification: .work,
                editedAt: referenceDate,
                displayName: "Documents & Notes",
                categoryName: "Productivity",
                symbolName: "doc.text.fill"
            ),
            AppClassification(
                stableTokenID: "token.app.team_chat",
                classification: .work,
                editedAt: referenceDate,
                displayName: "Team Chat",
                categoryName: "Business",
                symbolName: "bubble.left.and.bubble.right.fill"
            ),
            AppClassification(
                stableTokenID: "token.app.design_studio",
                classification: .work,
                editedAt: referenceDate,
                displayName: "Design Studio",
                categoryName: "Creative",
                symbolName: "paintbrush.pointed.fill"
            ),
            AppClassification(
                stableTokenID: "token.app.video_stream",
                classification: .relax,
                editedAt: referenceDate,
                displayName: "Video Streaming",
                categoryName: "Entertainment",
                symbolName: "play.rectangle.fill"
            ),
            AppClassification(
                stableTokenID: "token.app.community_feed",
                classification: .relax,
                editedAt: referenceDate,
                displayName: "Social Feed",
                categoryName: "Community",
                symbolName: "text.bubble.fill"
            ),
            AppClassification(
                stableTokenID: "token.app.photo_feed",
                classification: .relax,
                editedAt: referenceDate,
                displayName: "Photo & Stories",
                categoryName: "Social",
                symbolName: "photo.stack.fill"
            ),
            AppClassification(
                stableTokenID: "token.app.strategy_game",
                classification: .relax,
                editedAt: referenceDate,
                displayName: "Strategy & Games",
                categoryName: "Games",
                symbolName: "crown.fill"
            ),
            AppClassification(
                stableTokenID: "token.app.web_reader",
                classification: .unclassified,
                editedAt: referenceDate,
                displayName: "Browser & Reading",
                categoryName: "Web",
                symbolName: "globe"
            ),
            AppClassification(
                stableTokenID: "token.app.podcasts",
                classification: .unclassified,
                editedAt: referenceDate,
                displayName: "Audio & Podcasts",
                categoryName: "Audio",
                symbolName: "waveform"
            ),
            AppClassification(
                stableTokenID: "token.app.messages",
                classification: .unclassified,
                editedAt: referenceDate,
                displayName: "Messages",
                categoryName: "Communication",
                symbolName: "message.fill"
            ),
            AppClassification(
                stableTokenID: "token.app.maps",
                classification: .excluded,
                editedAt: referenceDate,
                displayName: "Maps & Navigation",
                categoryName: "Navigation",
                symbolName: "map.fill"
            ),
            AppClassification(
                stableTokenID: "token.app.authenticator",
                classification: .excluded,
                editedAt: referenceDate,
                displayName: "Security & Passwords",
                categoryName: "Utilities",
                symbolName: "lock.fill"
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
            (8, "token.app.linear", 18),
            (8, "token.app.slack", 12),
            (9, "token.app.notion", 28),
            (9, "token.app.safari_reading", 12),
            (10, "token.app.xcode", 32),
            (11, "token.app.figma", 21),
            (12, "token.app.youtube", 22),
            (12, "token.app.reddit", 14),
            (13, "token.app.messages", 14),
            (14, "token.app.notion", 18),
            (15, "token.app.podcasts", 10),
            (16, "token.app.Maps", 12),
            (18, "token.app.instagram", 18),
            (20, "token.app.chess", 12)
        ]

        for (idx, item) in todaySchedule.enumerated() {
            let tokenFixed = item.token == "token.app.Maps" ? "token.app.maps" : item.token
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
        let workTokens = ["token.app.notion", "token.app.linear", "token.app.slack", "token.app.xcode", "token.app.figma"]
        let relaxTokens = ["token.app.youtube", "token.app.reddit", "token.app.instagram", "token.app.chess"]
        let unclassifiedTokens = ["token.app.safari_reading", "token.app.podcasts", "token.app.messages"]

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

            // Split work across 2 work apps
            let workAppA = workTokens[dayOffset % workTokens.count]
            let workAppB = workTokens[(dayOffset + 2) % workTokens.count]
            let workMinutesA = (workTotalMinutes * 6) / 10
            let workMinutesB = workTotalMinutes - workMinutesA

            if let startA = calendar.date(byAdding: .hour, value: 9, to: dayStart) {
                buckets.append(
                    UsageBucket(
                        id: UUID(uuidString: String(format: "00000000-0000-0002-%04d-000000000001", dayOffset)) ?? UUID(),
                        intervalStart: startA,
                        intervalEnd: startA.addingTimeInterval(TimeInterval(workMinutesA * 60)),
                        sourceDurationSeconds: workMinutesA * 60,
                        appTokenID: workAppA,
                        sourceType: .sampleSeed,
                        lastObservedAt: startA
                    )
                )
            }

            if let startB = calendar.date(byAdding: .hour, value: 14, to: dayStart) {
                buckets.append(
                    UsageBucket(
                        id: UUID(uuidString: String(format: "00000000-0000-0002-%04d-000000000002", dayOffset)) ?? UUID(),
                        intervalStart: startB,
                        intervalEnd: startB.addingTimeInterval(TimeInterval(workMinutesB * 60)),
                        sourceDurationSeconds: workMinutesB * 60,
                        appTokenID: workAppB,
                        sourceType: .sampleSeed,
                        lastObservedAt: startB
                    )
                )
            }

            // Relax app
            let relaxApp = relaxTokens[dayOffset % relaxTokens.count]
            if let startRelax = calendar.date(byAdding: .hour, value: 19, to: dayStart) {
                buckets.append(
                    UsageBucket(
                        id: UUID(uuidString: String(format: "00000000-0000-0002-%04d-000000000003", dayOffset)) ?? UUID(),
                        intervalStart: startRelax,
                        intervalEnd: startRelax.addingTimeInterval(TimeInterval(relaxTotalMinutes * 60)),
                        sourceDurationSeconds: relaxTotalMinutes * 60,
                        appTokenID: relaxApp,
                        sourceType: .sampleSeed,
                        lastObservedAt: startRelax
                    )
                )
            }

            // Unclassified app
            let unclassApp = unclassifiedTokens[dayOffset % unclassifiedTokens.count]
            if let startUnclass = calendar.date(byAdding: .hour, value: 12, to: dayStart) {
                buckets.append(
                    UsageBucket(
                        id: UUID(uuidString: String(format: "00000000-0000-0002-%04d-000000000004", dayOffset)) ?? UUID(),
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
