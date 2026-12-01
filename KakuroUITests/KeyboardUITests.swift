import XCTest

/// A hardware keyboard, end to end. The key mapping has unit tests, and had
/// them in 1.2 too, when an attached keyboard did nothing at all on an iPad:
/// what was broken was the delivery of keys to the board, which only a
/// running app can show.
///
/// XCUITest on iOS delivers arrows, characters and Command chords but not
/// Escape or Backspace (measured on iOS 18.5: the app never sees them, while
/// the same keys sent as HID events work). Those two are covered by the
/// mapping tests in `KeyboardInputTests`; here 0 stands in for erase and a
/// second tap for deselect.
@MainActor
final class KeyboardUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTestResetState"]
        app.launch()
        XCTAssertTrue(app.buttons["Play"].waitForExistence(timeout: 10))
        app.buttons["Play"].tap()
        XCTAssertTrue(firstCell.waitForExistence(timeout: 30))
    }

    private var firstCell: XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH 'Row '")).firstMatch
    }

    private var firstCellValue: String { firstCell.value as? String ?? "" }

    private func press(_ key: XCUIKeyboardKey, _ flags: XCUIElement.KeyModifierFlags = []) {
        app.typeKey(key, modifierFlags: flags)
    }

    /// No touch at all before the first key: the board must not need a tap
    /// to start listening.
    func testKeysReachTheBoardWithoutATouch() {
        press(.rightArrow)
        XCTAssertTrue(firstCell.isSelected, "an arrow with nothing selected picks the first square")
        app.typeKey("5", modifierFlags: [])
        XCTAssertTrue(firstCellValue.hasPrefix("5"), "got: \(firstCellValue)")
        app.typeKey("z", modifierFlags: .command)
        XCTAssertFalse(firstCellValue.hasPrefix("5"), "Command-Z undoes the entry")
        app.typeKey("5", modifierFlags: [])
        app.typeKey("0", modifierFlags: [])
        XCTAssertFalse(firstCellValue.hasPrefix("5"), "0 erases")
        press(.downArrow)
        press(.upArrow)
        XCTAssertTrue(firstCell.isSelected, "arrows travel and come back")
    }

    /// Keys still arrive after the things that could take them away: the
    /// pad, the board, the pause screen.
    func testKeysSurviveTouchesAndPause() {
        firstCell.tap()
        app.buttons["Notes"].tap()
        app.buttons["Notes"].tap()
        app.typeKey("3", modifierFlags: [])
        XCTAssertTrue(firstCellValue.hasPrefix("3"), "after pad taps, got: \(firstCellValue)")

        app.buttons["More"].firstMatch.tap()
        app.buttons["Pause"].tap()
        XCTAssertTrue(app.buttons["Resume"].waitForExistence(timeout: 5))
        app.typeKey("4", modifierFlags: [])
        press(.space)
        XCTAssertTrue(firstCell.waitForExistence(timeout: 5), "Space resumes")
        XCTAssertTrue(firstCellValue.hasPrefix("3"), "a digit typed under the pause screen is dropped")
        app.typeKey("4", modifierFlags: [])
        XCTAssertTrue(firstCellValue.hasPrefix("4"), "after resuming, got: \(firstCellValue)")
    }

    /// The pad highlight ends when a square is selected, and a key can set
    /// and clear it like the pad does.
    func testHighlightEndsWithASelection() {
        let two = app.buttons["2"].firstMatch
        two.tap()
        XCTAssertTrue(two.isSelected, "2 is lit with nothing selected")
        firstCell.tap()
        XCTAssertFalse(two.isSelected, "selecting a square ends the highlight")

        firstCell.tap()   // a second tap deselects
        app.typeKey("2", modifierFlags: [])
        XCTAssertTrue(two.isSelected, "a digit key with nothing selected highlights")
        XCTAssertFalse(firstCellValue.hasPrefix("2"), "and enters nothing")
        app.typeKey("2", modifierFlags: [])
        XCTAssertFalse(two.isSelected, "the same key again clears it")
    }
}
