import Foundation

/// The onboarding screens in order. One idea per screen.
/// Raw values are what `--onboarding-step N` takes. Nothing here is persisted.
enum OnboardingPage: Int, CaseIterable {
    case welcome = 1
    case ratio
    case sort
    case split
    case privacy
    case access
    case workApps
    case relaxApps
    case devices
    case goal
    case widget
    case recap

    var next: OnboardingPage? { OnboardingPage(rawValue: rawValue + 1) }
    var previous: OnboardingPage? { OnboardingPage(rawValue: rawValue - 1) }

    /// Where Continue goes. A screen opened from the recap returns straight to it.
    func destination(editingFromRecap: Bool) -> OnboardingPage? {
        editingFromRecap && self != .recap ? .recap : next
    }

    var isSkippable: Bool {
        switch self {
        case .welcome, .privacy, .recap: return false
        default: return true
        }
    }

    /// Reads `--onboarding-step N`. Only honoured by DEBUG builds.
    static func requested(in arguments: [String]) -> OnboardingPage? {
        guard let flag = arguments.firstIndex(of: "--onboarding-step"),
              arguments.indices.contains(flag + 1),
              let number = Int(arguments[flag + 1]) else { return nil }
        return OnboardingPage(rawValue: number)
    }
}

// MARK: - Ratio dial (example data only)

struct OnboardingDial {
    static let range: ClosedRange<Double> = -300...330
    static let exampleTotalMinutes = 300

    var degrees: Double

    var isWork: Bool { degrees >= 0 }

    var ratio: Double {
        isWork ? 1.0 + degrees / 80.0 : max(0.0, 1.0 - abs(degrees) / 300.0)
    }

    var ratioText: String {
        ratio < 0.05 ? "< 0.1 : 1" : String(format: "%.1f : 1", ratio)
    }

    var workMinutes: Int { Int((Double(Self.exampleTotalMinutes) * ratio / (ratio + 1)).rounded()) }
    var relaxMinutes: Int { Self.exampleTotalMinutes - workMinutes }

    var verdict: String {
        if abs(degrees) < 2 { return "EVEN SPLIT" }
        return isWork ? "MORE WORK" : "MORE RELAX"
    }

    func nudged(by delta: Double) -> OnboardingDial {
        OnboardingDial(degrees: min(Self.range.upperBound, max(Self.range.lowerBound, degrees + delta)))
    }
}

// MARK: - Work / Relax sorting (example data only)

enum OnboardingBucket: String {
    case work = "Work"
    case relax = "Relax"
}

struct OnboardingExampleApp: Identifiable, Equatable {
    let id: String
    let symbol: String
    let minutes: Int
}

struct OnboardingSort {
    static let examples = [
        OnboardingExampleApp(id: "Code editor", symbol: "chevron.left.forwardslash.chevron.right", minutes: 110),
        OnboardingExampleApp(id: "Video streaming", symbol: "play.rectangle.fill", minutes: 50),
        OnboardingExampleApp(id: "Mail", symbol: "envelope.fill", minutes: 40),
        OnboardingExampleApp(id: "Games", symbol: "gamecontroller.fill", minutes: 30)
    ]

    private(set) var placements: [String: OnboardingBucket] = [:]

    var current: OnboardingExampleApp? { Self.examples.first { placements[$0.id] == nil } }

    mutating func place(_ bucket: OnboardingBucket) {
        guard let app = current else { return }
        placements[app.id] = bucket
    }

    mutating func reset() { placements = [:] }

    func count(in bucket: OnboardingBucket) -> Int {
        placements.values.filter { $0 == bucket }.count
    }

    func minutes(in bucket: OnboardingBucket) -> Int {
        Self.examples.filter { placements[$0.id] == bucket }.reduce(0) { $0 + $1.minutes }
    }

    var ratioText: String {
        OnboardingRatioText.make(work: minutes(in: .work), relax: minutes(in: .relax))
    }

    /// Which bin a released card lands in. `nil` when it was not dragged down far enough.
    static func bucket(forDragX x: CGFloat, y: CGFloat) -> OnboardingBucket? {
        guard y > 60, abs(x) > 20 else { return nil }
        return x < 0 ? .work : .relax
    }
}

enum OnboardingRatioText {
    static func make(work: Int, relax: Int) -> String {
        if relax > 0 { return String(format: "%.1f : 1", Double(work) / Double(relax)) }
        return work > 0 ? "All work" : "—"
    }
}

// MARK: - Split Time (example data only)

struct OnboardingSplit {
    static let totalMinutes = 60
    var workPercent: Double

    var workMinutes: Int { Int((Double(Self.totalMinutes) * workPercent / 100).rounded()) }
    var relaxMinutes: Int { Self.totalMinutes - workMinutes }

    func nudged(by delta: Double) -> OnboardingSplit {
        OnboardingSplit(workPercent: min(100, max(0, workPercent + delta)))
    }
}

// MARK: - Goal

struct OnboardingGoalDraft: Equatable {
    var workHours = 4
    var workMinutes = 0
    var relaxHours = 1
    var relaxMinutes = 40

    var totalWorkMinutes: Int { workHours * 60 + workMinutes }
    var chosenRelaxMinutes: Int { relaxHours * 60 + relaxMinutes }
    /// The stored relax ceiling never drops below 15 minutes.
    var savedRelaxMinutes: Int { max(15, chosenRelaxMinutes) }

    var ratio: Double? {
        chosenRelaxMinutes > 0 ? Double(totalWorkMinutes) / Double(chosenRelaxMinutes) : nil
    }

    var ratioText: String { ratio.map { String(format: "%.1f : 1", $0) } ?? "—" }

    var ratioRange: (min: Double, max: Double) {
        let base = ratio ?? Double(totalWorkMinutes) / Double(savedRelaxMinutes)
        return (max(0.2, (base * 0.85 * 10).rounded() / 10), (base * 1.15 * 10).rounded() / 10)
    }

    func goals(now: Date) -> [Goal] {
        let range = ratioRange
        let targets: [(GoalType, Int)] = [
            (.dailyWorkTarget, totalWorkMinutes),
            (.dailyRelaxCeiling, savedRelaxMinutes),
            (.workToRelaxRatioRange, totalWorkMinutes)
        ]
        return targets.map { type, minutes in
            Goal(type: type, targetMinutes: minutes, minRatio: range.min, maxRatio: range.max,
                 period: .daily, effectiveFrom: now, updatedAt: now)
        }
    }
}

// MARK: - Hold to begin

enum OnboardingHold {
    /// Progress points that fire a pulse. The gaps shrink so the hold feels like it is building.
    static let pulsePoints: [Double] = [0.0, 0.26, 0.47, 0.64, 0.77, 0.87, 0.95]

    static func pulseCount(at progress: Double) -> Int {
        pulsePoints.filter { progress >= $0 }.count
    }

    static func intensity(at progress: Double) -> Double {
        min(1, 0.4 + 0.6 * max(0, progress))
    }
}
