import Foundation

/// What the one-time unlock buys. Used to give the paywall contextual copy.
nonisolated enum PaidFeature: String, CaseIterable, Sendable, Identifiable {
    case advancedLessons
    case practiceDrills
    case teachingHints
    case largeBoards
    case stats

    var id: String { rawValue }

    var headline: String {
        switch self {
        case .advancedLessons: "The rest of the curriculum"
        case .practiceDrills: "Practice drills"
        case .teachingHints: "Hints that teach"
        case .largeBoards: "Large boards"
        case .stats: "Your progress"
        }
    }

    var pitch: String {
        switch self {
        case .advancedLessons:
            "Nine more lessons: Cross Reference, High & Low, Last Candidate, Only Place, Combination Logic and Sum Arithmetic, then the advanced ones after Innies & Outies: Pair Arithmetic, Region Totals and Two Choices."
        case .practiceDrills:
            "Targeted drills for every technique, with mastery tracking that knows what you've actually earned unaided."
        case .teachingHints:
            "A hint that names the technique and shows you where it applies, instead of filling in the cell for you."
        case .largeBoards:
            "The full-size puzzles, where the deeper techniques start to matter."
        case .stats:
            "Best times, solve counts and your mastery path across all twelve techniques."
        }
    }
}

/// Every gating decision in the app, as pure functions. Kept free of StoreKit
/// and of any actor isolation so the rules can be tested exhaustively without a
/// store connection — see `EntitlementTests`.
nonisolated enum FeatureGate {

    /// Free: the rules lesson, No Repeats, and Magic Blocks. Enough to learn the
    /// game and to feel what the hint engine would be doing for you.
    static let freeLessonCeiling: Technique = .magicBlock

    /// One advanced lesson is free as a teaser (Kai, 2026-12-01): Innies &
    /// Outies, the technique Kakuro players search for by name, and one whose
    /// rule needs nothing beyond adding clues up. Free players reach it
    /// without the mastery path in between; see `isMasteryBypassed`.
    static let teaserLesson: Technique = .innieOutie

    static func isLessonAvailable(_ technique: Technique?, unlocked: Bool) -> Bool {
        guard !unlocked else { return true }
        guard let technique else { return true }  // the rules lesson
        return technique <= freeLessonCeiling || technique == teaserLesson
    }

    /// The teaser opens whatever the mastery path says: the lessons before it
    /// are paid, so a free player could otherwise never reach it.
    static func isMasteryBypassed(_ technique: Technique?) -> Bool {
        technique == teaserLesson
    }

    static func isSizeAvailable(_ size: BoardSize, unlocked: Bool) -> Bool {
        unlocked || size != .large
    }

    /// Difficulty is never gated — a free player can play Hard on a small board.
    static func isDifficultyAvailable(_ difficulty: Difficulty, unlocked: Bool) -> Bool {
        true
    }

    static func isAvailable(_ feature: PaidFeature, unlocked: Bool) -> Bool {
        unlocked
    }

    // MARK: - The Daily exemption

    /// The Daily is free at every size it schedules.
    ///
    /// `DailySeed.spec` puts a `.large` board on Saturday and Sunday, and
    /// `.large` is behind the unlock. The schedule cannot move once shipped
    /// (`DailySeedTests` pins it), so the size gate simply does not apply here.
    /// A free player solving a large board every weekend is the best
    /// advertisement the paid tier has; `shouldOfferUnlock` is where that lands.
    ///
    /// A separate function rather than a special case inside `isSizeAvailable`,
    /// so the exemption reads as policy.
    static func isDailyAvailable(_ day: DayKey, unlocked: Bool) -> Bool {
        true
    }

    /// True when the board just finished was a taste of something the player
    /// does not own: a weekend Daily solved without the unlock.
    static func shouldOfferUnlock(afterSolving size: BoardSize,
                                  wasDaily: Bool, unlocked: Bool) -> Bool {
        wasDaily && !unlocked && !isSizeAvailable(size, unlocked: unlocked)
    }
}
