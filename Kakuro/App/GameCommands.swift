import SwiftUI

/// One thing a board screen offers the menu bar. Published with
/// `focusedSceneValue` on the Mac only, so a menu item acts on the game in the
/// front window and greys out when no board is showing.
struct BoardAction: Equatable {
    var enabled: Bool
    /// For items that show a state (Notes, Pause): drawn as a checkmark.
    var isOn = false
    var perform: () -> Void

    /// By the flags alone. The closure is new on every redraw, and a focused
    /// value that never compares equal is republished on every redraw, which
    /// kept Numeriqo's board screen from ever going idle.
    static func == (a: BoardAction, b: BoardAction) -> Bool {
        a.enabled == b.enabled && a.isOn == b.isOn
    }
}

extension FocusedValues {
    @Entry var undoAction: BoardAction?
    @Entry var hintAction: BoardAction?
    @Entry var notesAction: BoardAction?
    @Entry var pauseAction: BoardAction?
}

#if os(macOS)
/// The Mac's menu bar. Undo replaces the Edit menu's own (there is no text to
/// edit anywhere in the app); Hint, Notes and Pause get a Game menu. Hint is
/// ⇧⌘H because ⌘H is the system's Hide.
///
/// Digits, arrows, N and Backspace stay with the board (`PuzzleKeyboard`):
/// a menu item bound to a bare key would take it from every window.
struct GameCommands: Commands {
    @FocusedValue(\.undoAction) private var undo
    @FocusedValue(\.hintAction) private var hint
    @FocusedValue(\.notesAction) private var notes
    @FocusedValue(\.pauseAction) private var pause

    var body: some Commands {
        // One window: two would share one save slot and one running clock.
        CommandGroup(replacing: .newItem) {}
        CommandGroup(replacing: .undoRedo) {
            Button("Undo") { undo?.perform() }
                .keyboardShortcut("z")
                .disabled(!(undo?.enabled ?? false))
        }
        CommandMenu("Game") {
            Button("Hint") { hint?.perform() }
                .keyboardShortcut("h", modifiers: [.command, .shift])
                .disabled(!(hint?.enabled ?? false))
            Button((notes?.isOn ?? false) ? "Notes Off" : "Notes On") { notes?.perform() }
                .disabled(!(notes?.enabled ?? false))
            Divider()
            Button((pause?.isOn ?? false) ? "Resume" : "Pause") { pause?.perform() }
                .keyboardShortcut("p", modifiers: [.command, .option])
                .disabled(!(pause?.enabled ?? false))
        }
    }
}
#endif
