import Foundation

/// The teaching curriculum. Order is the source of truth for the solver loop,
/// difficulty grading, hint escalation, tutorial sequence, and practice menu.
nonisolated enum Technique: Int, CaseIterable, Codable, Sendable, Comparable, Identifiable {
    case duplicateInRun
    case magicBlock
    case crossReference
    case minMaxBounds
    case nakedSingle
    case hiddenSingle
    case combinationReduction
    case surplusDeficit
    // Advanced (1.3). Appended, never interleaved: the raw values above are
    // persisted in mastery records, and the core order drives generation.
    case innieOutie
    case regionPair
    case regionTotals
    case twoChoices

    var id: Int { rawValue }

    /// The eight techniques generation, grading and the dailies use.
    static let core: [Technique] = allCases.filter { !$0.isAdvanced }
    /// Taught in Learn's Advanced section; found only once the core stalls.
    static let advanced: [Technique] = allCases.filter(\.isAdvanced)

    var isAdvanced: Bool { self >= .innieOutie }

    static func < (lhs: Technique, rhs: Technique) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    var displayName: String {
        switch self {
        case .duplicateInRun: "No Repeats"
        case .magicBlock: "Magic Blocks"
        case .crossReference: "Cross Reference"
        case .minMaxBounds: "High & Low"
        case .nakedSingle: "Last Candidate"
        case .hiddenSingle: "Only Place"
        case .combinationReduction: "Combination Logic"
        case .surplusDeficit: "Sum Arithmetic"
        case .innieOutie: "Innies & Outies"
        case .regionPair: "Pair Arithmetic"
        case .regionTotals: "Region Totals"
        case .twoChoices: "Two Choices"
        }
    }
}

/// How far the logical solver may reach.
nonisolated enum SolverDepth: Sendable {
    /// The eight core techniques. Generation, grading, dailies.
    case core
    /// Core first, then the advanced techniques when the core stalls.
    case advanced
}

/// Structured facts about one technique application, rendered to prose by TechniqueContent.
nonisolated struct ExplanationData: Codable, Sendable, Equatable {
    /// The run(s) the deduction is about, by id.
    var runIDs: [Int] = []
    /// The digit(s) the deduction concerns.
    var digits: [Int] = []
    /// For magic blocks / combination arguments: the surviving combinations.
    var combinations: [UInt16] = []
    /// Region arithmetic: the cells inside the region whose digits are subtracted
    /// (innies) and the cells outside it whose digits are added (outies).
    var innies: [GridPosition] = []
    var outies: [GridPosition] = []
    /// Region arithmetic: what the open innies/outies must make (outies minus innies).
    var total: Int? = nil
    /// Two Choices: the cell the assumption was made in.
    var assumedCell: GridPosition? = nil
    /// Two Choices: how many forced steps it took to reach the contradiction.
    var chainLength: Int? = nil
}

nonisolated struct Placement: Sendable, Equatable, Codable {
    let position: GridPosition
    let digit: Int
}

nonisolated struct Elimination: Sendable, Equatable, Codable {
    let position: GridPosition
    /// Digits removed, as a bitmask.
    let digits: UInt16
}

/// One concrete application of a technique: what it places, what it eliminates,
/// and what to highlight when teaching it.
nonisolated struct TechniqueApplication: Sendable, Equatable {
    let technique: Technique
    var placements: [Placement] = []
    var eliminations: [Elimination] = []
    var focusCells: [GridPosition] = []
    var involvedRuns: [Int] = []
    var explanation = ExplanationData()
}
