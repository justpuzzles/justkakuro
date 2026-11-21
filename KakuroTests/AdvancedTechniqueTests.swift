import Foundation
import Testing
@testable import Kakuro

/// The advanced techniques (1.3): Innies & Outies, Pair Arithmetic, Region
/// Totals and Two Choices. Two promises matter most. Generation is untouched,
/// because the core depth never reaches them. And every step they take is
/// sound, because a hint that removes the answer is worse than no hint.
@Suite struct AdvancedTechniqueTests {

    nonisolated static let lessonBoards: [(Technique, KakuroPuzzle)] = [
        (.innieOutie, TutorialPuzzles.innieBoard),
        (.regionPair, TutorialPuzzles.pairBoard),
        (.regionTotals, TutorialPuzzles.regionTotalsBoard),
        (.twoChoices, TutorialPuzzles.twoChoicesBoard),
    ]

    nonisolated private static func pos(_ r: Int, _ c: Int) -> GridPosition { GridPosition(row: r, col: c) }

    // MARK: - The curriculum

    @Test func advancedTechniquesComeAfterTheCore() {
        #expect(Technique.core.count == 8)
        #expect(Technique.advanced == [.innieOutie, .regionPair, .regionTotals, .twoChoices])
        #expect(Technique.core.allSatisfy { core in Technique.advanced.allSatisfy { core < $0 } })
        // Raw values are persisted in mastery records; appending must not renumber.
        #expect(Technique.surplusDeficit.rawValue == 7)
        #expect(Technique.innieOutie.rawValue == 8)
    }

    // MARK: - Generation is untouched

    /// The core depth is what generation, grading and the dailies call. A
    /// generated board must never show an advanced technique in its profile.
    @Test func generatedBoardsNeverUseAdvancedTechniques() {
        for seed in UInt64(0)..<6 {
            for size in [BoardSize.small, .medium] {
                let g = KakuroGenerator.generate(.init(size: size, difficulty: .hard, seed: 0xAD &+ seed))
                #expect(g.techniqueProfile.keys.allSatisfy { !$0.isAdvanced },
                        "\(size) seed \(seed) profile has \(g.techniqueProfile.keys.filter(\.isAdvanced))")
            }
        }
    }

    /// On a core-solvable board the advanced depth takes the same path: the
    /// advanced detectors are consulted only when every core one returns nil.
    @Test func advancedDepthMatchesCoreOnGeneratedBoards() {
        for seed in UInt64(0)..<4 {
            let g = KakuroGenerator.generate(.init(size: .small, difficulty: .medium, seed: 0x5EED &+ seed))
            let core = LogicalSolver.solve(g.puzzle)
            let advanced = LogicalSolver.solve(g.puzzle, depth: .advanced)
            #expect(core.trace == advanced.trace)
        }
    }

    // MARK: - Lesson boards

    @Test(arguments: Technique.advanced)
    func lessonBoardNeedsItsTechnique(_ technique: Technique) {
        let puzzle = Self.lessonBoards.first { $0.0 == technique }!.1
        let unique = BacktrackingSolver.countSolutions(puzzle, limit: 2, nodeLimit: 200_000)
        #expect(!unique.aborted && unique.count == 1, "\(technique) lesson board is not unique")
        #expect(!LogicalSolver.solve(puzzle).solved, "the core alone solves the \(technique) board")
        let advanced = LogicalSolver.solve(puzzle, depth: .advanced)
        #expect(advanced.solved, "\(technique) lesson board is not solvable")
        let used = Set(advanced.trace.map(\.technique).filter(\.isAdvanced))
        #expect(used == [technique], "\(technique) board also needs \(used.subtracting([technique]))")
    }

    /// The first advanced step on each board is the one the lesson narrates.
    @Test func innieLessonFacts() {
        let puzzle = TutorialPuzzles.innieBoard
        let step = LogicalSolver.nextStep(puzzle: puzzle, board: TutorialPuzzles.basicsStall(puzzle))
        #expect(step?.technique == .innieOutie)
        #expect(step?.placements == [Placement(position: Self.pos(2, 3), digit: 5)])
        let regionSum = step!.explanation.runIDs.reduce(0) { $0 + puzzle.runs[$1].sum }
        let crossing = step!.involvedRuns.filter { !step!.explanation.runIDs.contains($0) }
            .reduce(0) { $0 + puzzle.runs[$1].sum }
        #expect(regionSum == 21 && crossing == 26)
        let detail = TechniqueContent.detail(for: step!, puzzle: puzzle)
        #expect(detail.contains("26 − 21 = 5"), "detail reads: \(detail)")
    }

    @Test func pairLessonFacts() {
        let puzzle = TutorialPuzzles.pairBoard
        let stall = TutorialPuzzles.basicsStall(puzzle)
        #expect(stall.notes(at: Self.pos(1, 3)) == [1, 3])
        #expect(stall.notes(at: Self.pos(1, 4)) == [1, 3])
        #expect(stall.notes(at: Self.pos(2, 3)) == [2, 4])
        #expect(stall.notes(at: Self.pos(2, 4)) == [4, 6])
        let step = LogicalSolver.nextStep(puzzle: puzzle, board: stall)
        #expect(step?.technique == .regionPair)
        #expect(step?.explanation.total == 8)
        #expect(Set(step?.explanation.outies ?? []) == [Self.pos(2, 3), Self.pos(2, 4)])
        #expect((step?.eliminations ?? []).sorted { $0.position < $1.position } == [
            Elimination(position: Self.pos(2, 3), digits: DigitSet.mask(4)),
            Elimination(position: Self.pos(2, 4), digits: DigitSet.mask(4)),
        ])
    }

    @Test func regionTotalsLessonFacts() {
        let puzzle = TutorialPuzzles.regionTotalsBoard
        let stall = TutorialPuzzles.basicsStall(puzzle)
        #expect(stall.notes(at: Self.pos(1, 4)) == [1, 2, 3])
        #expect(stall.notes(at: Self.pos(2, 4)) == [2, 3])
        #expect(stall.notes(at: Self.pos(2, 5)) == [2, 3])
        let step = LogicalSolver.nextStep(puzzle: puzzle, board: stall)
        #expect(step?.technique == .regionTotals)
        #expect(step?.explanation.total == 7)
        #expect(Set(step?.explanation.outies ?? []) == [Self.pos(1, 4), Self.pos(2, 4), Self.pos(2, 5)])
        // The clues the copy quotes: 6 across, 6 down and 7 down.
        let region = step!.explanation.runIDs.map { puzzle.runs[$0].sum }
        let crossing = step!.involvedRuns.filter { !step!.explanation.runIDs.contains($0) }
            .map { puzzle.runs[$0].sum }.sorted()
        #expect(region == [6] && crossing == [6, 7])
    }

    @Test func twoChoicesLessonFacts() {
        let puzzle = TutorialPuzzles.twoChoicesBoard
        let stall = TutorialPuzzles.basicsStall(puzzle)
        #expect(stall.entry(at: Self.pos(1, 2)) == 4)
        #expect(stall.notes(at: Self.pos(1, 4)) == [1, 2])
        #expect(stall.notes(at: Self.pos(2, 1)) == [8, 9])
        #expect(stall.notes(at: Self.pos(2, 2)) == [8, 9])
        let step = LogicalSolver.nextStep(puzzle: puzzle, board: stall)
        #expect(step?.technique == .twoChoices)
        #expect(step?.explanation.assumedCell == Self.pos(1, 4))
        #expect(step?.explanation.digits == [1, 2])
        #expect(step?.eliminations == [Elimination(position: Self.pos(1, 4), digits: DigitSet.mask(1))])
        // The lesson's chain by hand: 1 in the corner puts 2 beside and below
        // it, 25 across then needs a 6, and 10 down would repeat its 2.
        var state = LogicalSolver.State(puzzle: puzzle, board: stall)
        #expect(LogicalSolver.contradiction(assuming: 1, at: Self.pos(1, 4), puzzle: puzzle,
                                            state: state, maxSteps: LogicalSolver.maxChainLength) != nil)
        #expect(LogicalSolver.contradiction(assuming: 2, at: Self.pos(1, 4), puzzle: puzzle,
                                            state: state, maxSteps: LogicalSolver.maxChainLength) == nil)
        state.entries[Self.pos(1, 4)] = 1
        state.entries[Self.pos(1, 3)] = 2
        state.entries[Self.pos(2, 4)] = 2
        state.entries[Self.pos(2, 3)] = 6
        state.entries[Self.pos(3, 3)] = 2
        #expect(LogicalSolver.brokenRun(puzzle: puzzle, state: state) != nil)
    }

    /// After the scripted entries the exam is basics only, the promise each
    /// lesson's solveFreely line makes.
    @MainActor
    @Test(arguments: Technique.advanced)
    func advancedExamIsBasicsOnly(_ technique: Technique) async {
        let lesson = await TutorialPuzzles.lesson(for: technique)
        var board = lesson.startingBoard ?? BoardState()
        for step in lesson.steps {
            if case .requireEntry(_, let pos, let digit) = step {
                board.entries[pos] = digit
                board.notes[pos] = nil
            }
        }
        var state = LogicalSolver.State(puzzle: lesson.puzzle, board: board)
        for pos in board.entries.keys { state.candidates[pos] = nil }
        var guardSteps = 0
        while guardSteps < 200,
              LogicalSolver.nextStep(puzzle: lesson.puzzle, state: &state, apply: true, depth: .core) != nil {
            guardSteps += 1
        }
        #expect(lesson.puzzle.whitePositions.allSatisfy { state.entries[$0] == lesson.puzzle.solution(at: $0) },
                "\(technique) exam does not solve with the basics")
    }

    // MARK: - Drills

    @Test(arguments: Technique.advanced)
    func advancedDrillsNeedExactlyTheirTechnique(_ technique: Technique) {
        let grids = PracticeDrills.bakedGrids(for: technique)
        #expect(grids.count == 3)
        for (i, grid) in grids.enumerated() {
            let puzzle = KakuroBuilder.puzzle(fromSolutionGrid: grid)
            #expect(!LogicalSolver.solve(puzzle).solved, "\(technique) drill \(i): the core solves it")
            let advanced = LogicalSolver.solve(puzzle, depth: .advanced)
            #expect(advanced.solved, "\(technique) drill \(i) is not solvable")
            #expect(Set(advanced.trace.map(\.technique).filter(\.isAdvanced)) == [technique],
                    "\(technique) drill \(i) uses other advanced techniques")
        }
    }

    // MARK: - Soundness

    /// No advanced step may place a wrong digit or remove the right one, on any
    /// board the app ships with an advanced technique in it.
    @Test func advancedStepsAreSound() {
        var boards = Self.lessonBoards.map(\.1)
        for technique in Technique.advanced {
            boards += PracticeDrills.bakedGrids(for: technique).map(KakuroBuilder.puzzle(fromSolutionGrid:))
        }
        for puzzle in boards {
            for step in LogicalSolver.solve(puzzle, depth: .advanced).trace {
                for p in step.placements {
                    #expect(puzzle.solution(at: p.position) == p.digit, "\(step.technique) placed a wrong digit")
                }
                for e in step.eliminations {
                    #expect(!DigitSet.contains(e.digits, puzzle.solution(at: e.position)!),
                            "\(step.technique) removed the answer at \(e.position)")
                }
            }
        }
    }

    // MARK: - Hints and mastery

    /// The hint ladder reaches the advanced step on a stalled lesson board, and
    /// every rung has copy.
    @MainActor
    @Test(arguments: Technique.advanced)
    func hintsTeachTheAdvancedStep(_ technique: Technique) {
        let puzzle = Self.lessonBoards.first { $0.0 == technique }!.1
        let game = KakuroGame(puzzle: GeneratedPuzzle(puzzle: puzzle, difficulty: .hard,
                                                      techniqueProfile: [:]))
        game.seed(TutorialPuzzles.basicsStall(puzzle))
        let mastery = MasteryTracker()
        let engine = HintEngine()
        var hint = engine.hint(for: game, mastery: mastery)
        #expect(hint.application.technique == technique)
        while hint.level < .resolution {
            #expect(!hint.text.isEmpty)
            hint = engine.escalate(hint, for: game, mastery: mastery)
        }
        #expect(hint.text.contains("Apply"))
        #expect(!hint.highlightCells.isEmpty)
    }

    /// A player who finished the 1.2 curriculum must find the first advanced
    /// lesson open, not locked behind a lesson they already completed.
    @MainActor
    @Test func finishedCurriculumOpensTheAdvancedLessons() {
        let defaults = UserDefaults(suiteName: "advanced-\(UUID().uuidString)")!
        let store = ProgressStore(userDefaults: defaults)
        var old: [Technique: MasteryTracker.Record] = [:]
        for technique in Technique.core {
            old[technique] = MasteryTracker.Record(state: .practicing, lessonCompleted: true)
        }
        store.saveMastery(old)
        let mastery = MasteryTracker(store: store)
        #expect(mastery.state(of: .innieOutie) == .introduced)
        #expect(mastery.state(of: .regionPair) == .locked)
        // A fresh player is not jumped ahead.
        let fresh = MasteryTracker(store: ProgressStore(userDefaults: UserDefaults(suiteName: "fresh-\(UUID().uuidString)")!))
        #expect(fresh.state(of: .innieOutie) == .locked)
    }
}
