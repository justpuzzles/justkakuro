import Foundation
import SwiftUI
import Testing
@testable import Kakuro

/// The hardware-keyboard path. `PuzzleKeyCommand.from` takes a `KeyEquivalent`
/// rather than a `KeyPress` precisely so it can be exercised here.
@MainActor
@Suite struct KeyboardInputTests {

    private func makeGame(_ puzzle: KakuroPuzzle = Fixtures.small4x4) -> KakuroGame {
        KakuroGame(puzzle: GeneratedPuzzle(
            puzzle: puzzle, difficulty: .easy,
            techniqueProfile: LogicalSolver.solve(puzzle).histogram))
    }

    private func command(_ key: KeyEquivalent,
                         _ modifiers: EventModifiers = []) -> PuzzleKeyCommand? {
        PuzzleKeyCommand.from(key: key, modifiers: modifiers)
    }

    // MARK: - Key mapping

    @Test func theNumberRowEntersDigits() {
        for digit in 1...9 {
            let key = KeyEquivalent(Character("\(digit)"))
            #expect(command(key) == .digit(digit))
        }
    }

    /// 0 is not a Kakuro digit, so it is free to mean "empty this cell" without
    /// taking the hand off the number row.
    @Test func zeroAndBackspaceErase() {
        #expect(command("0") == .erase)
        #expect(command(.delete) == .erase)
        #expect(command(.deleteForward) == .erase)
    }

    /// SwiftUI is inconsistent with itself here: `KeyEquivalent.delete` is
    /// U+0008, but pressing Backspace delivers a `KeyPress` whose key is U+007F.
    /// Matching only the named constant compiles, reads correctly, and does
    /// nothing when the key is pressed, which is exactly what the first Mac
    /// build did.
    @Test func backspaceErasesWhicheverCharacterArrives() {
        #expect(KeyEquivalent.delete.character == "\u{08}",
                "if SwiftUI has fixed this, simplify the erase case")
        #expect(command(KeyEquivalent("\u{7F}")) == .erase,
                "the character the Backspace key actually delivers")
        #expect(command(KeyEquivalent("\u{08}")) == .erase)
    }

    @Test func arrowsMoveAndEscapeDeselects() {
        #expect(command(.upArrow) == .move(.up))
        #expect(command(.downArrow) == .move(.down))
        #expect(command(.leftArrow) == .move(.left))
        #expect(command(.rightArrow) == .move(.right))
        #expect(command(.escape) == .deselect)
    }

    @Test func nTogglesNotesInEitherCase() {
        #expect(command("n") == .toggleNotes)
        #expect(command("N", .shift) == .toggleNotes)
    }

    /// The modifier check has to be real, or a bare `z` would undo and typing
    /// would be unpredictable.
    @Test func undoNeedsCommand() {
        #expect(command("z", .command) == .undo)
        #expect(command("z") == nil)
    }

    /// Shortcuts belonging to the system or the menu bar must pass through
    /// rather than being swallowed by the board.
    @Test func modifiedKeysAreLeftAlone() {
        #expect(command("1", .command) == nil)
        #expect(command("q", .command) == nil)
        #expect(command("n", .control) == nil)
        #expect(command("5", .option) == nil)
    }

    @Test func unmappedKeysDoNothing() {
        for key: KeyEquivalent in ["a", "!", .tab] {
            #expect(command(key) == nil, "\(key.character) should not be bound")
        }
    }

    // MARK: - Selection movement

    @Test func movingFromNothingSelectedPicksTheFirstCell() {
        let game = makeGame()
        #expect(game.selected == nil)
        game.moveSelection(.right)
        #expect(game.selected == game.puzzle.whitePositions.min())
    }

    /// Black cells are stepped over, not stopped at, so arrowing off the end of
    /// a run lands in the next one.
    @Test func movementSkipsBlackCellsAndOnlyLandsOnWhite() {
        let game = makeGame()
        let start = game.puzzle.whitePositions.min()!
        game.selected = start
        for direction in SelectionDirection.allCases {
            game.selected = start
            game.moveSelection(direction)
            let landed = game.selected!
            #expect(game.puzzle.cells[landed.row][landed.col].isWhite,
                    "moved \(direction) onto a black cell at \(landed)")
        }
    }

    /// At the edge the selection stays put. Deselecting there would lose the
    /// player's place in the middle of typing.
    @Test func movementStopsAtTheEdgeWithoutDeselecting() {
        let game = makeGame()
        let first = game.puzzle.whitePositions.min()!
        game.selected = first
        // Walk left until it stops moving, then push once more.
        var previous: GridPosition?
        while game.selected != previous {
            previous = game.selected
            game.moveSelection(.left)
        }
        #expect(game.selected != nil, "ran off the left edge and lost the selection")
        game.moveSelection(.up)
        #expect(game.selected != nil, "ran off the top edge and lost the selection")
    }

    @Test func movementDoesNothingWhilePaused() {
        let game = makeGame()
        let start = game.puzzle.whitePositions.min()!
        game.selected = start
        game.pause()
        game.moveSelection(.right)
        #expect(game.selected == start, "a paused board should not accept movement")
    }

    // MARK: - Command routing

    @Test func digitsGoThroughTheSameEntryPathAsThePad() {
        let game = makeGame()
        let pos = game.puzzle.whitePositions.min()!
        game.selected = pos
        game.handle(.digit(3))
        #expect(game.board.entries[pos] == 3)
        game.handle(.erase)
        #expect(game.board.entries[pos] == nil)
    }

    @Test func notesModeRoutesDigitsToNotes() {
        let game = makeGame()
        let pos = game.puzzle.whitePositions.min()!
        game.selected = pos
        game.handle(.toggleNotes)
        #expect(game.notesMode)
        game.handle(.digit(4))
        #expect(game.board.entries[pos] == nil, "notes mode must not place an entry")
        #expect(game.board.notes(at: pos).contains(4))
    }

    @Test func undoThroughTheKeyboardUnwindsAnEntry() {
        let game = makeGame()
        let pos = game.puzzle.whitePositions.min()!
        game.selected = pos
        game.handle(.digit(2))
        #expect(game.board.entries[pos] == 2)
        game.handle(.undo)
        #expect(game.board.entries[pos] == nil)
    }

    @Test func escapeClearsTheSelection() {
        let game = makeGame()
        game.selected = game.puzzle.whitePositions.min()
        game.handle(.deselect)
        #expect(game.selected == nil)
    }

    /// Space and Return resume a paused game and do nothing to a live one.
    @Test func confirmResumesAPausedGameOnly() {
        #expect(command(.return) == .confirm)
        #expect(command(.space) == .confirm)
        let game = makeGame()
        let pos = game.puzzle.whitePositions.min()!
        game.selected = pos
        game.handle(.confirm)
        #expect(game.phase == .playing && game.board.entries[pos] == nil)
        game.pause()
        game.handle(.confirm)
        #expect(game.phase == .playing)
    }

    /// The pause screen covers the pad; a key must not flip a mode behind it.
    @Test func notesModeDoesNotToggleWhilePaused() {
        let game = makeGame()
        game.pause()
        game.handle(.toggleNotes)
        #expect(!game.notesMode)
    }

    /// The caller plays a haptic on true, so it has to mean "a digit went in".
    @Test func handleReportsOnlyDigitsThatLanded() {
        let game = makeGame()
        #expect(game.handle(.digit(3)) == false, "nothing selected: a highlight, not an entry")
        game.selected = game.puzzle.whitePositions.min()
        #expect(game.handle(.digit(3)))
        #expect(game.handle(.move(.right)) == false)
        game.pause()
        #expect(game.handle(.digit(4)) == false)
    }

    @Test func onlyTravelRepeatsWhileHeld() {
        #expect(PuzzleKeyCommand.move(.left).repeats)
        for command: PuzzleKeyCommand in [.digit(1), .erase, .undo, .toggleNotes, .deselect, .confirm] {
            #expect(!command.repeats)
        }
    }

    // MARK: - Digit highlight

    /// The iPad report: 2 was lit from the pad, a square was selected, and 2
    /// stayed lit with no way to switch it off.
    @Test func selectingASquareEndsTheHighlight() {
        let game = makeGame()
        game.toggleHighlight(2)
        #expect(game.highlightedDigit == 2)
        game.tap(game.puzzle.whitePositions.min()!)
        #expect(game.highlightedDigit == nil)

        game.selected = nil
        game.toggleHighlight(2)
        game.moveSelection(.right)
        #expect(game.highlightedDigit == nil, "arrowing onto a square selects it too")
    }

    @Test func theSameDigitAgainSwitchesTheHighlightOff() {
        let game = makeGame()
        game.toggleHighlight(2)
        game.toggleHighlight(2)
        #expect(game.highlightedDigit == nil)
        game.toggleHighlight(2)
        game.toggleHighlight(7)
        #expect(game.highlightedDigit == 7)
    }

    @Test func aHighlightNeedsNothingSelected() {
        let game = makeGame()
        game.selected = game.puzzle.whitePositions.min()
        game.toggleHighlight(2)
        #expect(game.highlightedDigit == nil)
    }

    /// The keyboard follows the pad: a digit with nothing selected highlights,
    /// and Escape backs out of the selection first, then the highlight.
    @Test func keysHighlightAndEscapeClears() {
        let game = makeGame()
        game.handle(.digit(4))
        #expect(game.highlightedDigit == 4)
        #expect(game.board.entries.isEmpty)
        game.handle(.deselect)
        #expect(game.highlightedDigit == nil)
    }

    /// Squares holding the digit are where it is, not where it can't go.
    @Test func squaresHoldingTheHighlightedDigitAreNotDimmed() {
        let game = makeGame()
        let pos = game.puzzle.whitePositions.min()!
        game.place(2, at: pos)
        game.toggleHighlight(2)
        #expect(!game.isDimmedByHighlight(at: pos))
        let mate = game.puzzle.runs(containing: pos).first!.cells.first { $0 != pos }!
        #expect(game.isDimmedByHighlight(at: mate), "2 is spent in this run")
    }

    #if os(iOS)
    // MARK: - Physical keys (iPhone and iPad)

    private func physical(_ usage: UIKeyboardHIDUsage, _ characters: String = "",
                          _ modifiers: UIKeyModifierFlags = []) -> PuzzleKeyCommand? {
        PuzzleKeyCommand.from(usage: usage, characters: characters, modifiers: modifiers)
    }

    /// By position, so AZERTY's number row (symbols unless shifted) still
    /// types digits, with or without Shift.
    @Test func numberRowAndNumberPadEnterDigitsByPosition() {
        #expect(physical(.keyboard1, "&") == .digit(1))
        #expect(physical(.keyboard9, "ç") == .digit(9))
        #expect(physical(.keyboard5, "5", .shift) == .digit(5))
        #expect(physical(.keypad1, "1", .numericPad) == .digit(1))
        #expect(physical(.keypad9, "9", .numericPad) == .digit(9))
    }

    @Test func physicalKeysCoverTheRestOfTheBoard() {
        #expect(physical(.keyboard0, "0") == .erase)
        #expect(physical(.keypad0, "0", .numericPad) == .erase)
        #expect(physical(.keyboardDeleteOrBackspace) == .erase)
        #expect(physical(.keyboardDeleteForward) == .erase)
        #expect(physical(.keyboardEscape) == .deselect)
        #expect(physical(.keyboardSpacebar, " ") == .confirm)
        #expect(physical(.keyboardReturnOrEnter, "\r") == .confirm)
        #expect(physical(.keyboardLeftArrow) == .move(.left))
        #expect(physical(.keyboardRightArrow) == .move(.right))
        #expect(physical(.keyboardUpArrow) == .move(.up))
        #expect(physical(.keyboardDownArrow) == .move(.down))
        #expect(physical(.keyboardN, "n") == .toggleNotes)
        #expect(physical(.keyboardA, "a") == nil)
    }

    /// Z and N go by character: on a German keyboard the key that types Z
    /// sits where Y does on a US one.
    @Test func undoFollowsTheLayoutAndNeedsCommand() {
        #expect(physical(.keyboardY, "z", .command) == .undo)
        #expect(physical(.keyboardZ, "y", .command) == nil)
        #expect(physical(.keyboardZ, "z") == nil)
        #expect(physical(.keyboard1, "1", .command) == nil)
        #expect(physical(.keyboard5, "5", .alternate) == nil)
        #expect(physical(.keyboardN, "n", .control) == nil)
    }
    #endif
}
