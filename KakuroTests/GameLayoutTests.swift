import CoreGraphics
import Testing
@testable import Kakuro

/// The play screen's arrangement for each window an iPhone Duo (and an iPad
/// or a Mac) can hand it. The folded cases are the ones that matter most:
/// the board must land wholly on one side of an active fold.
@Suite struct GameLayoutTests {
    let innerPortrait = CGSize(width: 637, height: 840)
    let innerLandscape = CGSize(width: 860, height: 600)

    @Test func outerDisplayKeepsThePhoneLayout() {
        let plan = GameLayout(size: CGSize(width: 380, height: 600), fold: nil, regular: false)
        #expect(!plan.isWide)
        #expect(plan.statusAboveBoard)
        #expect(plan.controls == .pad)
        #expect(plan.boardRegion == nil)
    }

    @Test func innerPortraitAddsTheCombinationsStrip() {
        let plan = GameLayout(size: innerPortrait, fold: nil, regular: true)
        #expect(!plan.isWide)
        #expect(plan.controls == .stripAndPad(statusFirst: false))
        #expect(plan.controlsWidth == GameLayout.tallControlsWidth)
    }

    @Test func innerLandscapeGetsTheSideColumn() throws {
        let plan = GameLayout(size: innerLandscape, fold: nil, regular: true)
        #expect(plan.isWide)
        #expect(plan.controls == .sideColumn)
        let column = try #require(plan.columnWidth)
        #expect((240...340).contains(column))
    }

    @Test func wideCompactWindowKeepsTheOldColumn() {
        let plan = GameLayout(size: CGSize(width: 800, height: 400), fold: nil, regular: false)
        #expect(plan.controls == .narrowColumn)
    }

    /// A compact window never folds: the fold is ignored rather than
    /// splitting a phone-width layout.
    @Test func foldIsIgnoredInACompactWindow() {
        let fold = ActiveFold(frame: CGRect(x: 0, y: 290, width: 380, height: 34))
        let plan = GameLayout(size: CGSize(width: 380, height: 600), fold: fold, regular: false)
        #expect(plan.boardRegion == nil)
        #expect(plan.controls == .pad)
    }

    @Test func tabletopPutsTheBoardAboveTheFold() {
        let fold = ActiveFold(frame: CGRect(x: 0, y: 400, width: innerPortrait.width, height: 34))
        let plan = GameLayout(size: innerPortrait, fold: fold, regular: true)
        #expect(!plan.isWide)
        #expect(plan.boardRegion?.height == 400)
        #expect(plan.spacing == 34)
        #expect(!plan.statusAboveBoard)
        #expect(plan.controls == .stripAndPad(statusFirst: true))
    }

    @Test func bookPutsTheBoardLeadingOfTheFold() {
        let fold = ActiveFold(frame: CGRect(x: 420, y: 0, width: 34, height: innerLandscape.height))
        let plan = GameLayout(size: innerLandscape, fold: fold, regular: true)
        #expect(plan.isWide)
        #expect(plan.boardRegion?.width == 420)
        #expect(plan.spacing == 34)
        #expect(plan.controls == .sideColumn)
        // The column fits in what is left past the fold.
        #expect((plan.columnWidth ?? .infinity) <= innerLandscape.width - 454)
    }

    /// The fold's direction, not the window's shape, decides: a wide window
    /// with a horizontal fold still stacks either side of it.
    @Test func foldDirectionWinsOverWindowShape() {
        let fold = ActiveFold(frame: CGRect(x: 0, y: 280, width: innerLandscape.width, height: 34))
        let plan = GameLayout(size: innerLandscape, fold: fold, regular: true)
        #expect(!plan.isWide)
        #expect(plan.boardRegion?.height == 280)
    }
}
