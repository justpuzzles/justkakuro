import Foundation

/// Hand-crafted lesson boards (machine-verified by TutorialFixtureTests) and
/// the lesson scripts themselves.
nonisolated enum TutorialPuzzles {

    // MARK: - Boards

    /// The 2x2 rules board: 3→ = {1,2}, 4↓ = {1,3} — every cell is forced.
    ///   .   4↓  7↓
    ///   3→  1   2
    ///   8→  3   5
    static var rulesBoard: KakuroPuzzle {
        KakuroBuilder.puzzle(fromSolutionGrid: [
            [nil, nil, nil],
            [nil, 1, 2],
            [nil, 3, 5],
        ])
    }

    /// Magic-block showcase: 17→ {8,9}, 16↓ {7,9}, 24→ {7,8,9}, 23↓ {6,8,9}.
    static var magicBoard: KakuroPuzzle {
        KakuroBuilder.puzzle(fromSolutionGrid: [
            [nil, nil, nil, nil],
            [nil, 9, 8, nil],
            [nil, 7, 9, 8],
            [nil, nil, 6, 9],
        ])
    }

    /// Cross-reference showcase: no run is magic, so intersections do all the
    /// work. Verified unique (many 2x2 sum sets are not — see TutorialFixtureTests).
    ///   .    8↓  10↓
    ///   12→  3   9
    ///   6→   5   1
    static var crossBoard: KakuroPuzzle {
        KakuroBuilder.puzzle(fromSolutionGrid: [
            [nil, nil, nil],
            [nil, 3, 9],
            [nil, 5, 1],
        ])
    }

    /// No-repeat showcase. Every deduction here is a no-repeat kill, and that is
    /// load-bearing: drop the rule and the board has three solutions.
    /// 6→ over three cells is {1,2,3} (not 2+2+2); 4↓ is {1,3} (not 2+2);
    /// the 19→ run rejects both remaining orderings on a repeat (3,8,8 / 1,9,9).
    ///   .    4↓  11↓ 10↓
    ///   6→   1   2   3
    ///  19→   3   9   7
    static var noRepeatBoard: KakuroPuzzle {
        KakuroBuilder.puzzle(fromSolutionGrid: [
            [nil, nil, nil, nil],
            [nil, 1, 2, 3],
            [nil, 3, 9, 7],
        ])
    }

    // MARK: - Advanced boards (1.3)
    //
    // Found by a bench search over small random shapes: unique, the core
    // techniques stall on them, and the named advanced technique is the only
    // advanced step the solve needs. Each lesson starts from `basicsStall`, so
    // the copy can talk about the notes the player sees. TutorialFixtureTests
    // pins every fact the copy states.

    /// Innies & Outies. The bottom-right square's across clues make 7 + 14 = 21;
    /// its down clues make 12 + 14 = 26 and cover one more cell, above the
    /// square, which is therefore 5.
    ///   .    6↓  14↓  .    .
    ///   7→   2   5    12↓  .
    ///  18→   4   9    5    14↓
    ///             7→  1    6
    ///            14→  6    8
    static var innieBoard: KakuroPuzzle {
        KakuroBuilder.puzzle(fromSolutionGrid: [
            [nil, nil, nil, nil, nil],
            [nil, 2, 5, nil, nil],
            [nil, 4, 9, 5, nil],
            [nil, nil, nil, 1, 6],
            [nil, nil, nil, 6, 8],
        ])
    }

    /// Pair Arithmetic. 4 across is {1,3}; the down clues 5 and 7 through it
    /// make 12, so the two cells under it make 8, and they share a run.
    static var pairBoard: KakuroPuzzle {
        KakuroBuilder.puzzle(fromSolutionGrid: [
            [nil, nil, nil, nil, nil],
            [nil, nil, nil, 3, 1],
            [nil, 5, 1, 2, 6],
            [nil, 6, 8, nil, nil],
        ])
    }

    /// Region Totals. The 6 across at the bottom right and the down clues 6
    /// and 7 through it leave three cells above it making 7; two of those are
    /// {2,3} side by side, so the third is 2.
    static var regionTotalsBoard: KakuroPuzzle {
        KakuroBuilder.puzzle(fromSolutionGrid: [
            [nil, nil, nil, nil, nil, nil],
            [nil, 5, 1, 6, 2, nil],
            [nil, 9, 8, 7, 3, 2],
            [nil, nil, nil, nil, 1, 5],
        ])
    }

    /// Two Choices. The top-right corner is 1 or 2. With 1 there, 7 across
    /// and 3 down put 2s beside and below it, 25 across forces a 6, and 10 down
    /// would need a second 2.
    static var twoChoicesBoard: KakuroPuzzle {
        KakuroBuilder.puzzle(fromSolutionGrid: [
            [nil, nil, nil, nil, nil],
            [nil, nil, 4, 1, 2],
            [nil, 9, 8, 7, 1],
            [nil, 1, 7, 2, nil],
        ])
    }

    /// The board as the core techniques leave it: their digits placed, their
    /// candidates as notes. Where an advanced lesson starts.
    static func basicsStall(_ puzzle: KakuroPuzzle) -> BoardState {
        var state = LogicalSolver.State(puzzle: puzzle)
        while LogicalSolver.nextStep(puzzle: puzzle, state: &state, apply: true, depth: .core) != nil,
              !state.candidates.isEmpty {}
        var board = BoardState()
        board.entries = state.entries
        for (pos, cands) in state.candidates where cands != 0 {
            board.notes[pos] = Set(DigitSet.digits(cands))
        }
        return board
    }

    // MARK: - Lessons

    /// Cheap metadata for menus — building a full lesson may generate a board.
    struct LessonInfo: Identifiable {
        let technique: Technique?
        let title: String
        let summary: String
        var id: String { technique.map { "t\($0.rawValue)" } ?? "rules" }
        var isAdvanced: Bool { technique?.isAdvanced ?? false }
    }

    static var lessonInfos: [LessonInfo] {
        [LessonInfo(technique: nil, title: "How Kakuro works",
                    summary: "Runs, clues, and the no-repeat rule")]
            + Technique.allCases.map {
                LessonInfo(technique: $0, title: $0.displayName,
                           summary: TechniqueContent.rule(for: $0))
            }
    }

    /// Lessons with a hand-authored board and script. These load instantly;
    /// everything else pays for a drill search (see `generatedLesson`), so the
    /// early curriculum must stay on this list. `TutorialFixtureTests` iterates it.
    static let bakedTechniques: [Technique?] = [nil, .duplicateInRun, .magicBlock, .crossReference]
        + Technique.advanced.map { $0 }

    /// The hand-authored lesson for a technique, or nil if it has none.
    @MainActor
    static func bakedLesson(for technique: Technique?) -> TutorialLesson? {
        switch technique {
        case nil: rulesLesson
        case .duplicateInRun: noRepeatLesson
        case .magicBlock: magicBlockLesson
        case .crossReference: crossReferenceLesson
        case .innieOutie: innieLesson
        case .regionPair: pairLesson
        case .regionTotals: regionTotalsLesson
        case .twoChoices: twoChoicesLesson
        default: nil
        }
    }

    /// Builds the full lesson. May generate a drill board — call off-main.
    @MainActor
    static func lesson(for technique: Technique?) async -> TutorialLesson {
        if let baked = bakedLesson(for: technique) { return baked }
        switch technique {
        case .some(let technique): return await generatedLesson(for: technique)
        case nil: return rulesLesson  // unreachable: nil is always baked
        }
    }

    @MainActor
    private static var rulesLesson: TutorialLesson {
        let a = GridPosition(row: 1, col: 1)
        let b = GridPosition(row: 1, col: 2)
        let c = GridPosition(row: 2, col: 1)
        let d = GridPosition(row: 2, col: 2)
        return TutorialLesson(
            id: "rules",
            technique: nil,
            title: "How Kakuro works",
            summary: "Runs, clues, and the no-repeat rule",
            puzzle: rulesBoard,
            steps: [
                .say("Kakuro is a crossword with sums instead of words. Each white cell takes a digit from 1 to 9."),
                .sayHighlighting("A row or column of white cells is a run. The clue in the split cell is the run's total: top-right for across, bottom-left for down.", [a, b, c, d]),
                .sayHighlighting("This across run must add to 3. Two different digits that sum to 3: only 1 and 2. A digit never repeats inside a run.", [a, b]),
                .sayHighlighting("Which order? The down clue decides. This column adds to 4, so its two digits are 1 and 3. The shared cell must work for both.", [a, c]),
                .requireEntry("The shared cell appears in both {1,2} and {1,3}, so it must be 1. \(InputWording.placeDigit(1))", a, 1),
                .requireEntry("With 1 placed, the across run needs 2 more. Place the 2.", b, 2),
                .requireEntry("The down run needs 3 more. Place the 3.", c, 3),
                .requireEntry("Last cell: the bottom row must total 8, and 8 − 3 = 5.", d, 5),
                .celebrate("That's Kakuro: every run adds to its clue, no digit repeats in a run, and crossings decide the order. You just solved your first board."),
            ]
        )
    }

    /// Lesson 2. Sits between the rules lesson (4 cells, every one forced) and
    /// Magic Blocks (7 cells, 2 forced): 6 cells, 3 forced, then a 3-cell exam.
    /// After the scripted entries the solver's tail is duplicateInRun ×3 →
    /// magicBlock ×3 → minMaxBounds → nakedSingle ×3 — nothing past the
    /// curriculum position this lesson occupies.
    @MainActor
    private static var noRepeatLesson: TutorialLesson {
        let a = GridPosition(row: 1, col: 1)  // 1
        let b = GridPosition(row: 1, col: 2)  // 2
        let c = GridPosition(row: 1, col: 3)  // 3
        let d = GridPosition(row: 2, col: 1)  // 3
        let e = GridPosition(row: 2, col: 2)  // 9
        return TutorialLesson(
            id: "norepeat",
            technique: .duplicateInRun,
            title: Technique.duplicateInRun.displayName,
            summary: "One digit, once per run",
            puzzle: noRepeatBoard,
            steps: [
                .say(TechniqueContent.lesson(for: .duplicateInRun)),
                .sayHighlighting("Six across, three cells. 2+2+2 makes six, but a digit never repeats inside a run, so the only set left is 1, 2 and 3.", [a, b, c]),
                .sayHighlighting("Four down has the same trap: not 2+2. It has to be 1 and 3.", [a, d]),
                .requireEntry("So this cell is 1 or 3. If it were 1, the 19 across would need 18 from two cells, and that's 9+9, a repeat. Place the 3.", d, 3),
                .requireEntry("Four down is settled now: its other cell takes the 1.", a, 1),
                .sayHighlighting("Place a digit, then sweep both of its runs. The 1 is spent, so the rest of the six across is 2 and 3.", [b, c]),
                .requireEntry("19 across already has its 3, so the last two cells make 16. Since 8+8 is out, that leaves 7 and 9. That forces 11 down to be 2+9, not 3+8. Place the 9.", e, 9),
                .solveFreely("Three cells left. Each run tells you exactly what's missing, and nothing repeats."),
                .celebrate("No Repeats does the quiet work: every digit you place is crossed off two runs at once, and every tidy even split (2+2, 8+8, 2+2+2) is illegal."),
            ]
        )
    }

    @MainActor
    private static var magicBlockLesson: TutorialLesson {
        let topLeft = GridPosition(row: 1, col: 1)
        let topRight = GridPosition(row: 1, col: 2)
        return TutorialLesson(
            id: "magic",
            technique: .magicBlock,
            title: Technique.magicBlock.displayName,
            summary: "Sums with only one digit set",
            puzzle: magicBoard,
            steps: [
                .say(TechniqueContent.lesson(for: .magicBlock)),
                .sayHighlighting("17 across in two cells: the only pair is 8+9. That's a magic block: before knowing the order, you know the digits.", [topLeft, topRight]),
                .sayHighlighting("The crossing 16 down is also magic: {7,9}. The shared corner must be in both {8,9} and {7,9}, so only 9 fits.", [topLeft]),
                .requireEntry("Place the 9 where the two magic blocks cross.", topLeft, 9),
                .requireEntry("The 17 run's other cell takes the remaining 8.", topRight, 8),
                .solveFreely("The rest of the board is magic blocks crossing magic blocks. Finish it"
                              + (InputWording.cluesOpen
                                 ? ", and \(InputWording.pressLowercased) a clue any time to see a run's combinations."
                                 : ".")),
                .celebrate("Magic blocks first, always. Low sums (3, 4, 6, 7) and high sums (16, 17, 23, 24) are where every Kakuro cracks open."),
            ]
        )
    }

    @MainActor
    private static var crossReferenceLesson: TutorialLesson {
        let corner = GridPosition(row: 1, col: 1)
        return TutorialLesson(
            id: "cross",
            technique: .crossReference,
            title: Technique.crossReference.displayName,
            summary: "Two clues, one cell",
            puzzle: crossBoard,
            steps: [
                .say(TechniqueContent.lesson(for: .crossReference)),
                .sayHighlighting("No magic blocks here. 12 across can be 3+9, 4+8 or 5+7. But the down run's options overlap it in only a few digits.", [corner]),
                .requireNote("Work the corner: 12 across allows 3, 4, 5, 7, 8 and 9; 8 down allows 1, 2, 3, 5, 6 and 7. Note the overlap: 3, 5 and 7.", corner, [3, 5, 7]),
                .solveFreely("Keep crossing clues until digits are forced. Solve the board, and lean on your notes."),
                .celebrate("Cross-referencing turns two vague clues into one sharp fact. With magic blocks, it carries you through most easy puzzles."),
            ]
        )
    }

    // MARK: - Advanced lessons

    @MainActor
    private static var innieLesson: TutorialLesson {
        let square = [GridPosition(row: 3, col: 3), GridPosition(row: 3, col: 4),
                      GridPosition(row: 4, col: 3), GridPosition(row: 4, col: 4)]
        let outie = GridPosition(row: 2, col: 3)
        return TutorialLesson(
            id: "innies",
            technique: .innieOutie,
            title: Technique.innieOutie.displayName,
            summary: "Two sets of clues, one block",
            puzzle: innieBoard,
            steps: [
                .say(TechniqueContent.lesson(for: .innieOutie)),
                .sayHighlighting("Your notes show where the basics stop. Look at the bottom-right square instead: its across clues, 7 and 14, make 21. That's what the four cells add up to.", square),
                .sayHighlighting("Its down clues, 12 and 14, make 26. They cover the same four cells, plus one more sticking out above the square.", square + [outie]),
                .requireEntry("Same four cells, two totals, so the cell sticking out makes up the difference: 26 − 21 = 5. Place it.", outie, 5),
                .solveFreely("With the 5 in, the basics take over again. Finish the board."),
                .celebrate("That's Innies & Outies. Wherever runs box in a block, compare its across clues with its down clues: what sticks out is the difference."),
            ],
            startingBoard: basicsStall(innieBoard)
        )
    }

    @MainActor
    private static var pairLesson: TutorialLesson {
        let top = [GridPosition(row: 1, col: 3), GridPosition(row: 1, col: 4)]
        let left = GridPosition(row: 2, col: 3)
        let right = GridPosition(row: 2, col: 4)
        return TutorialLesson(
            id: "pairs",
            technique: .regionPair,
            title: Technique.regionPair.displayName,
            summary: "Two cells, one known total",
            puzzle: pairBoard,
            steps: [
                .say(TechniqueContent.lesson(for: .regionPair)),
                .sayHighlighting("4 across at the top is 1 and 3. The order doesn't matter yet: together they make 4.", top),
                .sayHighlighting("The two down clues through it, 5 and 7, make 12. They cover the 4 across and the two cells under it.", top + [left, right]),
                .sayHighlighting("So those two cells make 12 − 4 = 8. They share the middle row, so 4 + 4 is out.", [left, right]),
                .requireEntry("Your notes give this cell 2 or 4. A 4 would need another 4 beside it, so it's 2.", left, 2),
                .requireEntry("Its partner completes the 8. Place the 6.", right, 6),
                .solveFreely("The basics finish it from here."),
                .celebrate("Pair Arithmetic: when the block sums leave two cells, their total is a clue of its own."),
            ],
            startingBoard: basicsStall(pairBoard)
        )
    }

    @MainActor
    private static var regionTotalsLesson: TutorialLesson {
        let bottom = [GridPosition(row: 3, col: 4), GridPosition(row: 3, col: 5)]
        let top = GridPosition(row: 1, col: 4)
        let middle = [GridPosition(row: 2, col: 4), GridPosition(row: 2, col: 5)]
        return TutorialLesson(
            id: "regiontotals",
            technique: .regionTotals,
            title: Technique.regionTotals.displayName,
            summary: "A few cells, one known total",
            puzzle: regionTotalsBoard,
            steps: [
                .say(TechniqueContent.lesson(for: .regionTotals)),
                .sayHighlighting("6 across at the bottom right covers two cells. The down clues through them, 6 and 7, make 13.", bottom),
                .sayHighlighting("Those two down runs also cover three cells above it. Take away the 6 across, and these three make 13 − 6 = 7.", [top] + middle),
                .sayHighlighting("Look at your notes: the two middle cells are both 2 or 3, side by side in one run. Whatever the order, they make 5.", middle),
                .requireEntry("That leaves 7 − 5 = 2 for the top cell. Place it.", top, 2),
                .requireEntry("6 down is 1, 2 and 3, and its 2 is spent now. The cell below takes the 3.", middle[0], 3),
                .solveFreely("The rest is the basics. Finish the board."),
                .celebrate("Region Totals: a total doesn't need to pin one cell to be useful. Pair up what you know and the rest falls out."),
            ],
            startingBoard: basicsStall(regionTotalsBoard)
        )
    }

    @MainActor
    private static var twoChoicesLesson: TutorialLesson {
        let corner = GridPosition(row: 1, col: 4)
        let beside = GridPosition(row: 1, col: 3)
        let below = GridPosition(row: 2, col: 4)
        let middleRow = (1...4).map { GridPosition(row: 2, col: $0) }
        let tenDown = (1...3).map { GridPosition(row: $0, col: 3) }
        return TutorialLesson(
            id: "twochoices",
            technique: .twoChoices,
            title: Technique.twoChoices.displayName,
            summary: "Try one, prove the other",
            puzzle: twoChoicesBoard,
            steps: [
                .say(TechniqueContent.lesson(for: .twoChoices)),
                .sayHighlighting("The basics stop here. The top-right corner is 1 or 2. Suppose it's 1, and follow only what that forces.", [corner]),
                .sayHighlighting("7 across is 1, 2 and 4, so its 2 goes beside the corner. 3 down is 1 and 2, so its 2 goes below it.", [beside, below]),
                .sayHighlighting("The middle row makes 25. Its first two cells are 8 and 9, which is 17, and the 2 makes 19. The third cell would be 6.", middleRow),
                .sayHighlighting("Then 10 down has 2 and 6 in its top two cells, so its last cell would need another 2. Two 2s in one run.", tenDown),
                .requireEntry("The corner can't be 1, so it's 2. Place it.", corner, 2),
                .solveFreely("The 2 settles the top row and the right column. Finish the board."),
                .celebrate("Two Choices is the last resort: use it only on a cell with two candidates, and only follow moves you're forced into."),
            ],
            startingBoard: basicsStall(twoChoicesBoard)
        )
    }

    /// Techniques without a scripted board teach with a short lesson and a
    /// free-solve exam on a generated board known to require them.
    @MainActor
    static func generatedLesson(for technique: Technique,
                                control: KakuroGenerator.Control = .none) async -> TutorialLesson {
        // `await Task.detached {}.value` does not forward cancellation, and
        // `control.isCancelled` is evaluated on the detached task, so Back
        // used to leave the generator running to the end. Forwarded here the
        // way PracticeView.buildDrill does it.
        let task = Task.detached(priority: .userInitiated) {
            PracticeDrills.drillPuzzle(for: technique, control: control)
        }
        let generated = await withTaskCancellationHandler {
            await task.value
        } onCancel: {
            task.cancel()
        }
        return TutorialLesson(
            id: "t\(technique.rawValue)",
            technique: technique,
            title: technique.displayName,
            summary: TechniqueContent.rule(for: technique),
            puzzle: generated.puzzle,
            steps: [
                .say(TechniqueContent.lesson(for: technique)),
                .say(TechniqueContent.rule(for: technique)),
                .solveFreely("Solve this board. It needs \(technique.displayName) at least once."
                              + (InputWording.cluesOpen
                                 ? " \(InputWording.press) any clue to see which digit sets still fit."
                                 : "")),
                .celebrate("\(technique.displayName) added to your toolkit. Drill it in Practice to make it automatic."),
            ],
            techniqueProfile: generated.techniqueProfile
        )
    }
}
