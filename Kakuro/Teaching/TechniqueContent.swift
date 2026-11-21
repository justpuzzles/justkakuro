import Foundation

/// All teaching copy: renders a TechniqueApplication's structured facts into
/// short, plain-language explanations. One voice everywhere: direct, concrete,
/// never mystical about "logic".
nonisolated enum TechniqueContent {

    // MARK: - Per-technique rule (the one-liner shown at hint level 2)

    static func rule(for technique: Technique) -> String {
        switch technique {
        case .duplicateInRun:
            "A digit can appear only once in a run. Anything already placed is off the table for the rest of its row and column runs."
        case .magicBlock:
            "Some sums have exactly one set of digits. That's a magic block: a 2-cell 17 can only be 8+9, and a 3-cell 6 can only be 1+2+3."
        case .crossReference:
            "Every cell belongs to two runs. Only digits possible in both the across run and the down run can go there."
        case .minMaxBounds:
            "Check what the rest of the run can still add up to. If a digit would push the sum too high or leave it unreachable, it's out."
        case .nakedSingle:
            "When only one candidate is left in a cell, that's the answer. Place it."
        case .hiddenSingle:
            "If a digit the run needs fits in only one of its cells, it must go there, whatever else that cell could be."
        case .combinationReduction:
            "Play the remaining combinations against each other: a digit that appears in no workable arrangement can be crossed off."
        case .surplusDeficit:
            "Add up what's certain and subtract from the clue. When one cell is left, arithmetic hands you its digit."
        case .innieOutie:
            "A group of runs and the runs crossing it count almost the same cells. The difference between their clue totals belongs to the cell that sticks out."
        case .regionPair:
            "When the clue arithmetic leaves two cells, you know their total. Keep only the digits that have a partner in the other cell."
        case .regionTotals:
            "Three or four cells left over still have a fixed total. A digit the others can't balance is out."
        case .twoChoices:
            "A cell with two candidates: try one and follow only the forced moves. If a run breaks, the other digit is the answer."
        }
    }

    /// A short lesson paragraph for tutorials and the practice menu.
    static func lesson(for technique: Technique) -> String {
        switch technique {
        case .duplicateInRun:
            "Kakuro's one hard rule inside a run: no digit repeats. Every placement you make immediately narrows its row run and its column run. Make that your reflex: place a digit, then sweep both runs."
        case .magicBlock:
            "The fastest wins in Kakuro come from sums with a single possible digit set. Learn the short list (3, 4, 16, 17 in two cells; 6, 7, 23, 24 in three) and scan for them first. They anchor everything else."
        case .crossReference:
            "A cell answers to two clues at once. Work out the digits its across run allows, then its down run, and keep only the overlap. Where a magic block crosses another run, this often pins a cell exactly."
        case .minMaxBounds:
            "Every partial run leaves a remainder. If two cells must make 6, no cell can hold 7. If they must make 16, nothing below 7 works. High and low bounds quietly rule out most of the pad."
        case .nakedSingle:
            "Keep notes as you go. The moment eliminations leave one candidate in a cell, it's decided. Enter it and let the new digit ripple through both runs."
        case .hiddenSingle:
            "Sometimes a cell has options, but the run doesn't. If every remaining combination needs a 9 and only one cell can still take it, the 9 is placed for you."
        case .combinationReduction:
            "When simple checks stall, line up the run's surviving combinations and try to arrange them against the crossing constraints. Digits that appear in no arrangement are gone, and runs often collapse entirely."
        case .surplusDeficit:
            "Totals are information. Sum the certain cells, subtract from the clue, and the remainder belongs to whatever is left. On tangled boards this arithmetic cracks cells no elimination can reach."
        case .innieOutie:
            "Pick a block of the board. Its across clues add up to the block's total, and so do its down clues, as long as both cover exactly the same cells. When one set covers an extra cell, that cell is the difference between the two totals. Experts call it an outie, or an innie when it sits inside and only one side covers it."
        case .regionPair:
            "The same block arithmetic often leaves two cells instead of one. You can't place them yet, but you know what they make together. If they must make 8 and share a run, 4+4 is out, and a digit with no partner on the other side goes too."
        case .regionTotals:
            "With three or four cells left over, the total still holds. Look at what the cells can be: when two of them are 2 and 3 in some order, they make 5 between them, and whatever they leave belongs to the third."
        case .twoChoices:
            "When nothing else works, find a cell with only two candidates and try one. Follow only moves you're forced into, a handful at most. If a run can't add up or a digit repeats, your guess was wrong and the other digit is right. It's not guessing if you can prove it."
        }
    }

    // MARK: - Contextual copy for a concrete application

    static func nudge(for step: TechniqueApplication, puzzle: KakuroPuzzle) -> String {
        let place = regionPhrase(for: step, puzzle: puzzle)
        switch step.technique {
        case .duplicateInRun:
            return "A digit already on the board is doing more work than you've used \(place)."
        case .magicBlock:
            return "There's a magic block \(place), a sum with only one possible digit set."
        case .crossReference:
            return "Two clues overlap \(place); their crossing narrows a cell nicely."
        case .minMaxBounds:
            return "The remaining sum \(place) is tighter than it looks."
        case .nakedSingle:
            return "A cell \(place) is down to its last candidate."
        case .hiddenSingle:
            return "A run \(place) needs a digit that has only one home."
        case .combinationReduction:
            return "Compare the surviving combinations \(place). They agree on more than you'd think."
        case .surplusDeficit:
            return "Try the arithmetic \(place): the certain cells nearly settle the run."
        case .innieOutie:
            return "Compare the clues of a block \(place) with the clues crossing it. One cell sticks out."
        case .regionPair:
            return "Block arithmetic \(place) leaves two cells with a known total."
        case .regionTotals:
            return "Block arithmetic \(place) leaves a few cells with a known total. Some digits can't balance it."
        case .twoChoices:
            return "A cell \(place) has two candidates, and one of them breaks a run within a few moves."
        }
    }

    static func detail(for step: TechniqueApplication, puzzle: KakuroPuzzle) -> String {
        switch step.technique {
        case .duplicateInRun:
            let digits = list(step.explanation.digits)
            return "The highlighted run already contains \(digits). Cross \(step.explanation.digits.count == 1 ? "it" : "them") out of the empty cells."
        case .magicBlock:
            if let combo = step.explanation.combinations.first {
                let digits = list(DigitSet.digits(combo))
                let run = step.involvedRuns.first.map { puzzle.runs[$0] }
                let sum = run.map { "\($0.sum)" } ?? "this sum"
                return "\(sum) in \(run?.length ?? 0) cells works only as \(digits). Note those digits. Nothing else can enter this run."
            }
            return rule(for: .magicBlock)
        case .crossReference:
            let digits = list(step.explanation.digits)
            return "Where these two runs cross, only \(digits) satisfy both clues."
        case .minMaxBounds:
            let digits = list(step.explanation.digits)
            return "Given what the rest of the run can still hold, \(digits) can't fit in the highlighted cell."
        case .nakedSingle:
            if let placement = step.placements.first {
                return "Only \(placement.digit) is left for the highlighted cell."
            }
            return rule(for: .nakedSingle)
        case .hiddenSingle:
            if let placement = step.placements.first {
                return "Every combination for this run includes \(placement.digit), and only the highlighted cell can take it."
            }
            return rule(for: .hiddenSingle)
        case .combinationReduction:
            return "Arranging the run's remaining combinations against the crossing runs rules out the crossed digits."
        case .surplusDeficit:
            if let placement = step.placements.first {
                return "Subtract the settled cells from the clue: the highlighted cell must be \(placement.digit)."
            }
            return rule(for: .surplusDeficit)
        case .innieOutie:
            let sums = regionSums(step, puzzle: puzzle)
            if let placement = step.placements.first {
                let sticksOut = step.explanation.outies.contains(placement.position)
                let arithmetic = sums.adjusted
                    ? "Count the digits already placed, and"
                    : (sticksOut ? "\(sums.crossing) − \(sums.region) = \(placement.digit), so"
                                 : "\(sums.region) − \(sums.crossing) = \(placement.digit), so")
                return "The highlighted block's \(sums.regionWord) clues make \(sums.region); the \(sums.crossingWord) clues crossing it make \(sums.crossing). "
                    + (sticksOut ? "Those also cover one cell outside the block. " : "Those miss one cell inside the block. ")
                    + "\(arithmetic) that cell is \(placement.digit)."
            }
            return rule(for: .innieOutie)
        case .regionPair, .regionTotals:
            let sums = regionSums(step, puzzle: puzzle)
            let open = step.explanation.outies.count + step.explanation.innies.count
            let total = step.explanation.total ?? 0
            let what: String
            if step.explanation.innies.isEmpty {
                what = "the \(open) cells sticking out make \(total) together"
            } else if step.explanation.outies.isEmpty {
                what = "the \(open) cells inside it make \(-total) together"
            } else {
                what = "the cells sticking out make \(total) more than the ones inside"
            }
            let digits = list(step.explanation.digits)
            return "The block's \(sums.regionWord) clues make \(sums.region) and the \(sums.crossingWord) clues crossing it make \(sums.crossing), so \(what). \(digits) can't be part of that."
        case .twoChoices:
            let digits = step.explanation.digits
            guard digits.count == 2 else { return rule(for: .twoChoices) }
            let moves = step.explanation.chainLength ?? 0
            let after = moves == 0 ? "straight away" : (moves == 1 ? "one forced move later" : "\(moves) forced moves later")
            return "If the highlighted cell were \(digits[0]), \(after) the highlighted run couldn't be completed. So it isn't \(digits[0]): it's \(digits[1])."
        }
    }

    /// Clue totals for a region step: the block's own runs and the crossing runs.
    private static func regionSums(_ step: TechniqueApplication, puzzle: KakuroPuzzle)
        -> (region: Int, crossing: Int, regionWord: String, crossingWord: String, adjusted: Bool) {
        let regionIDs = step.explanation.runIDs
        let crossingIDs = step.involvedRuns.filter { !regionIDs.contains($0) }
        let region = regionIDs.reduce(0) { $0 + puzzle.runs[$1].sum }
        let crossing = crossingIDs.reduce(0) { $0 + puzzle.runs[$1].sum }
        let across = regionIDs.first.map { puzzle.runs[$0].orientation == .across } ?? true
        // `total` is the open cells' share; it differs from the clue difference
        // when some of the cells sticking out are already placed.
        let adjusted = step.explanation.total != crossing - region
        return (region, crossing, across ? "across" : "down", across ? "down" : "across", adjusted)
    }

    static func resolution(for step: TechniqueApplication, puzzle: KakuroPuzzle) -> String {
        if let placement = step.placements.first {
            return "\(detail(for: step, puzzle: puzzle)) \(InputWording.press) Apply to place \(placement.digit)."
        }
        return "\(detail(for: step, puzzle: puzzle)) \(InputWording.press) Apply to update the notes."
    }

    // MARK: - Helpers

    private static func regionPhrase(for step: TechniqueApplication, puzzle: KakuroPuzzle) -> String {
        guard let cell = step.focusCells.first ?? step.placements.first?.position else {
            return "on the board"
        }
        let third = puzzle.rows / 3
        let vertical = cell.row <= third ? "top" : (cell.row > puzzle.rows - third - 1 ? "bottom" : "middle")
        let horizontal = cell.col <= third ? "left" : (cell.col > puzzle.cols - third - 1 ? "right" : "center")
        if vertical == "middle" && horizontal == "center" {
            return "in the middle of the board"
        }
        return "in the \(vertical) \(horizontal)"
    }

    private static func list(_ digits: [Int]) -> String {
        let strings = digits.map(String.init)
        switch strings.count {
        case 0: return "nothing"
        case 1: return strings[0]
        case 2: return "\(strings[0]) and \(strings[1])"
        default: return strings.dropLast().joined(separator: ", ") + " and " + strings.last!
        }
    }
}
