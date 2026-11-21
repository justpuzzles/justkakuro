import Foundation

/// The advanced techniques (1.3). They run only after every core technique
/// stalls (`SolverDepth.advanced`), and generation never asks for them, so they
/// cannot move a generated board, a daily or a difficulty score.
///
/// Every detector is sound against the current candidates: it only removes a
/// digit that no solution consistent with those candidates can hold.
nonisolated extension LogicalSolver {

    // MARK: - Regions

    /// A region for innie/outie arithmetic: a connected group of same-direction
    /// runs, the crossing runs that touch it, and what the clue totals say.
    struct RegionArithmetic: Sendable {
        /// The runs whose cells make up the region.
        let regionRuns: [Int]
        /// The crossing runs touching the region.
        let crossingRuns: [Int]
        /// Cells of the crossing runs that stick out of the region: added.
        let outies: [GridPosition]
        /// Region cells that no crossing run covers: subtracted.
        let innies: [GridPosition]
        /// sum(crossing clues) − sum(region clues) = sum(outies) − sum(innies).
        let delta: Int
    }

    /// Largest group of region runs tried. Three covers every board shape the
    /// lessons use and keeps the search small on an 11x11 board.
    static let maxRegionRuns = 3

    /// Every region of up to `maxRegionRuns` connected same-direction runs, in a
    /// fixed order (smaller first, then by run ids), across first then down.
    static func regions(in puzzle: KakuroPuzzle) -> [RegionArithmetic] {
        var result: [RegionArithmetic] = []
        for orientation in [RunOrientation.across, .down] {
            let own = puzzle.runs.filter { $0.orientation == orientation }
            // Two same-direction runs are neighbours when one crossing run touches both.
            var crossingOf: [Int: Set<Int>] = [:]
            for run in own {
                var set = Set<Int>()
                for pos in run.cells {
                    if let pair = puzzle.runIndex[pos],
                       let other = orientation == .across ? pair.down : pair.across {
                        set.insert(other)
                    }
                }
                crossingOf[run.id] = set
            }
            var neighbours: [Int: [Int]] = [:]
            for a in own {
                neighbours[a.id] = own.filter { b in
                    b.id != a.id && !(crossingOf[a.id] ?? []).isDisjoint(with: crossingOf[b.id] ?? [])
                }.map(\.id).sorted()
            }
            var seen = Set<[Int]>()
            var frontier: [[Int]] = own.map { [$0.id] }
            for size in 1...maxRegionRuns {
                var next: [[Int]] = []
                for group in frontier {
                    let key = group.sorted()
                    guard seen.insert(key).inserted else { continue }
                    if let region = region(puzzle: puzzle, runs: key, crossingOf: crossingOf) {
                        result.append(region)
                    }
                    guard size < maxRegionRuns else { continue }
                    for id in key {
                        for n in neighbours[id] ?? [] where !key.contains(n) {
                            next.append((key + [n]).sorted())
                        }
                    }
                }
                frontier = next.sorted { $0.lexicographicallyPrecedes($1) }
            }
        }
        return result
    }

    private static func region(puzzle: KakuroPuzzle, runs ids: [Int],
                               crossingOf: [Int: Set<Int>]) -> RegionArithmetic? {
        let regionCells = Set(ids.flatMap { puzzle.runs[$0].cells })
        let crossing = ids.reduce(into: Set<Int>()) { $0.formUnion(crossingOf[$1] ?? []) }.sorted()
        let crossingCells = Set(crossing.flatMap { puzzle.runs[$0].cells })
        let outies = crossingCells.subtracting(regionCells).sorted()
        let innies = regionCells.subtracting(crossingCells).sorted()
        guard !outies.isEmpty || !innies.isEmpty else { return nil }
        let delta = crossing.reduce(0) { $0 + puzzle.runs[$1].sum }
            - ids.reduce(0) { $0 + puzzle.runs[$1].sum }
        return RegionArithmetic(regionRuns: ids, crossingRuns: crossing,
                                outies: outies, innies: innies, delta: delta)
    }

    /// The region equation reduced to its open cells: sum(open outies) −
    /// sum(open innies) = total.
    private static func openEquation(_ region: RegionArithmetic, state: State)
        -> (outies: [GridPosition], innies: [GridPosition], total: Int) {
        var total = region.delta
        var outies: [GridPosition] = []
        var innies: [GridPosition] = []
        for pos in region.outies {
            if let d = state.entries[pos] { total -= d } else { outies.append(pos) }
        }
        for pos in region.innies {
            if let d = state.entries[pos] { total += d } else { innies.append(pos) }
        }
        return (outies, innies, total)
    }

    private static func application(_ technique: Technique, region: RegionArithmetic,
                                    open: (outies: [GridPosition], innies: [GridPosition], total: Int),
                                    puzzle: KakuroPuzzle) -> TechniqueApplication {
        let regionCells = region.regionRuns.flatMap { puzzle.runs[$0].cells }
        let focus = Array(Set(regionCells + open.outies + open.innies)).sorted()
        return TechniqueApplication(
            technique: technique,
            focusCells: focus,
            involvedRuns: region.regionRuns + region.crossingRuns,
            explanation: ExplanationData(
                runIDs: region.regionRuns,
                innies: open.innies,
                outies: open.outies,
                total: open.total
            )
        )
    }

    // MARK: - Innies & Outies

    /// A group of runs and the runs crossing it cover almost the same cells.
    /// Subtracting one set of clues from the other leaves the digit of the one
    /// cell that only one side covers.
    static func detectInnieOutie(puzzle: KakuroPuzzle, state: inout State) -> TechniqueApplication? {
        for region in regions(in: puzzle) {
            let open = openEquation(region, state: state)
            guard open.outies.count + open.innies.count == 1 else { continue }
            let pos = open.outies.first ?? open.innies[0]
            let digit = open.outies.isEmpty ? -open.total : open.total
            let cands = state.candidates[pos] ?? DigitSet.all
            guard (1...9).contains(digit), DigitSet.contains(cands, digit),
                  DigitSet.count(cands) > 1 else { continue }
            var step = application(.innieOutie, region: region, open: open, puzzle: puzzle)
            step.placements = [Placement(position: pos, digit: digit)]
            step.explanation.digits = [digit]
            return step
        }
        return nil
    }

    // MARK: - Pair Arithmetic

    /// The same region arithmetic, when two cells are left open: their total
    /// (two outies, two innies) or their difference (one of each) is fixed, so
    /// any digit without a partner in the other cell is out.
    static func detectRegionPair(puzzle: KakuroPuzzle, state: inout State) -> TechniqueApplication? {
        for region in regions(in: puzzle) {
            let open = openEquation(region, state: state)
            let cells = open.outies + open.innies
            guard cells.count == 2 else { continue }
            let (a, b) = (cells[0], cells[1])
            let signA = open.outies.contains(a) ? 1 : -1
            let signB = open.outies.contains(b) ? 1 : -1
            let candsA = state.candidates[a] ?? DigitSet.all
            let candsB = state.candidates[b] ?? DigitSet.all
            // Two cells in one run cannot share a digit.
            let shareRun = !Set(puzzle.runs(containing: a).map(\.id))
                .isDisjoint(with: puzzle.runs(containing: b).map(\.id))
            var keepA: UInt16 = 0
            var keepB: UInt16 = 0
            for x in DigitSet.digits(candsA) {
                for y in DigitSet.digits(candsB) where !(shareRun && x == y) {
                    if signA * x + signB * y == open.total {
                        keepA |= DigitSet.mask(x)
                        keepB |= DigitSet.mask(y)
                    }
                }
            }
            var eliminations: [Elimination] = []
            if candsA & ~keepA != 0 { eliminations.append(Elimination(position: a, digits: candsA & ~keepA)) }
            if candsB & ~keepB != 0 { eliminations.append(Elimination(position: b, digits: candsB & ~keepB)) }
            guard !eliminations.isEmpty, keepA != 0, keepB != 0 else { continue }
            var step = application(.regionPair, region: region, open: open, puzzle: puzzle)
            step.eliminations = eliminations
            step.explanation.digits = DigitSet.digits((candsA & ~keepA) | (candsB & ~keepB))
            return step
        }
        return nil
    }

    // MARK: - Region Totals

    /// Region arithmetic with three or four open cells: their signed total is
    /// fixed, so a digit that would push the rest past what their candidates can
    /// reach is out. The region version of High & Low.
    static func detectRegionTotals(puzzle: KakuroPuzzle, state: inout State) -> TechniqueApplication? {
        for region in regions(in: puzzle) {
            let open = openEquation(region, state: state)
            let cells = open.outies + open.innies
            guard (3...4).contains(cells.count) else { continue }
            let signs = cells.map { open.outies.contains($0) ? 1 : -1 }
            let cands = cells.map { state.candidates[$0] ?? DigitSet.all }
            // Cell pairs that share a run must differ.
            var mustDiffer: [[Bool]] = Array(repeating: Array(repeating: false, count: cells.count), count: cells.count)
            for i in cells.indices {
                let ri = Set(puzzle.runs(containing: cells[i]).map(\.id))
                for j in cells.indices where j != i {
                    mustDiffer[i][j] = !ri.isDisjoint(with: puzzle.runs(containing: cells[j]).map(\.id))
                }
            }
            var keep = [UInt16](repeating: 0, count: cells.count)
            var chosen = [Int](repeating: 0, count: cells.count)
            func recurse(_ i: Int, _ acc: Int) {
                if i == cells.count {
                    if acc == open.total {
                        for k in cells.indices { keep[k] |= DigitSet.mask(chosen[k]) }
                    }
                    return
                }
                for d in DigitSet.digits(cands[i]) {
                    if (0..<i).contains(where: { mustDiffer[i][$0] && chosen[$0] == d }) { continue }
                    chosen[i] = d
                    recurse(i + 1, acc + signs[i] * d)
                }
            }
            recurse(0, 0)
            guard keep.allSatisfy({ $0 != 0 }) else { continue }
            var eliminations: [Elimination] = []
            var removed: UInt16 = 0
            for k in cells.indices where cands[k] & ~keep[k] != 0 {
                eliminations.append(Elimination(position: cells[k], digits: cands[k] & ~keep[k]))
                removed |= cands[k] & ~keep[k]
            }
            guard !eliminations.isEmpty else { continue }
            var step = application(.regionTotals, region: region, open: open, puzzle: puzzle)
            step.eliminations = eliminations
            step.explanation.digits = DigitSet.digits(removed)
            return step
        }
        return nil
    }

    // MARK: - Two Choices

    /// Longest chain of forced core steps followed after an assumption. Short on
    /// purpose: a person can follow eight steps, not eighty.
    static let maxChainLength = 8

    /// A cell with two candidates: assume one, follow only the forced core steps,
    /// and if a run breaks, the other candidate is the answer. Picks the shortest
    /// such chain on the board, so the explanation stays one a player can follow.
    static func detectTwoChoices(puzzle: KakuroPuzzle, state: inout State) -> TechniqueApplication? {
        var best: (pos: GridPosition, wrong: Int, other: Int, length: Int, run: Int)? = nil
        for (pos, cands) in state.candidates.sorted(by: { $0.key < $1.key }) where DigitSet.count(cands) == 2 {
            let digits = DigitSet.digits(cands)
            for (assumed, other) in [(digits[0], digits[1]), (digits[1], digits[0])] {
                let limit = min(maxChainLength, (best?.length ?? maxChainLength + 1) - 1)
                guard limit >= 0,
                      let broken = contradiction(assuming: assumed, at: pos, puzzle: puzzle,
                                                 state: state, maxSteps: limit) else { continue }
                if best == nil || broken.steps < best!.length {
                    best = (pos, assumed, other, broken.steps, broken.run)
                }
            }
        }
        guard let best else { return nil }
        let conflict = puzzle.runs[best.run]
        return TechniqueApplication(
            technique: .twoChoices,
            eliminations: [Elimination(position: best.pos, digits: DigitSet.mask(best.wrong))],
            focusCells: Array(Set([best.pos] + conflict.cells)).sorted(),
            involvedRuns: Array(Set(puzzle.runs(containing: best.pos).map(\.id) + [best.run])).sorted(),
            explanation: ExplanationData(
                runIDs: [best.run],
                digits: [best.wrong, best.other],
                assumedCell: best.pos,
                chainLength: best.length
            )
        )
    }

    /// Places `digit` at `pos`, then applies up to `maxSteps` core steps. Returns
    /// the run that breaks and how many steps it took, or nil if nothing breaks.
    static func contradiction(assuming digit: Int, at pos: GridPosition, puzzle: KakuroPuzzle,
                              state: State, maxSteps: Int) -> (run: Int, steps: Int)? {
        var probe = state
        probe.entries[pos] = digit
        probe.candidates[pos] = nil
        if let run = brokenRun(puzzle: puzzle, state: probe) { return (run, 0) }
        var steps = 0
        while steps < maxSteps,
              nextStep(puzzle: puzzle, state: &probe, apply: true, depth: .core) != nil {
            steps += 1
            if let run = brokenRun(puzzle: puzzle, state: probe) { return (run, steps) }
        }
        return nil
    }

    /// The first run that can no longer be completed: a repeated digit, a full
    /// run on the wrong total, an open cell with no candidates, or no digit set
    /// left that fits its clue.
    static func brokenRun(puzzle: KakuroPuzzle, state: State) -> Int? {
        for run in puzzle.runs {
            var used: UInt16 = 0
            var placedSum = 0
            var open = 0
            for cell in run.cells {
                if let d = state.entries[cell] {
                    if DigitSet.contains(used, d) { return run.id }
                    used |= DigitSet.mask(d)
                    placedSum += d
                } else {
                    open += 1
                    if (state.candidates[cell] ?? DigitSet.all) & ~used == 0 { return run.id }
                }
            }
            if open == 0 {
                if placedSum != run.sum { return run.id }
            } else if SumCombinations.combinations(sum: run.sum, length: run.length,
                                                   usedDigits: used).isEmpty {
                return run.id
            }
        }
        return nil
    }
}
