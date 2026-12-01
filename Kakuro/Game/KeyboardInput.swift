import SwiftUI

/// Which way the selection moves.
nonisolated enum SelectionDirection: Sendable, CaseIterable, Hashable {
    case up, down, left, right

    var delta: (row: Int, col: Int) {
        switch self {
        case .up: (-1, 0)
        case .down: (1, 0)
        case .left: (0, -1)
        case .right: (0, 1)
        }
    }
}

/// What a keystroke means inside a puzzle.
///
/// Kept separate from the views, and built from a `KeyEquivalent` rather than a
/// `KeyPress`, because `KeyPress` cannot be constructed outside SwiftUI's own
/// event delivery. A mapping that can only be exercised by pressing keys by hand
/// is a mapping with no tests.
nonisolated enum PuzzleKeyCommand: Equatable, Sendable, Hashable {
    case digit(Int)
    case erase
    case toggleNotes
    case undo
    case deselect
    case move(SelectionDirection)
    /// Return or Space: resumes a paused game. Nothing else, so a stray
    /// Return on a live board is harmless.
    case confirm

    /// Whether holding the key down keeps firing. Only travel does: a held
    /// digit would enter and clear its square in turn.
    var repeats: Bool {
        if case .move = self { true } else { false }
    }

    static func from(key: KeyEquivalent, modifiers: EventModifiers) -> PuzzleKeyCommand? {
        // Command is the only modifier that carries meaning, and only for undo.
        // Everything else with a modifier belongs to the system or the menu bar,
        // so it is passed through rather than swallowed.
        if modifiers.contains(.command) {
            return key.character == "z" ? .undo : nil
        }
        guard !modifiers.contains(.control), !modifiers.contains(.option) else { return nil }

        switch key.character {
        case "1"..."9":
            return .digit(key.character.wholeNumberValue!)
        // 0 is not a Kakuro digit, so it is free to mean "empty this cell",
        // which is where a hand on the number row already is.
        //
        // Both backspace characters are listed on purpose. `KeyEquivalent.delete`
        // is U+0008, but pressing Backspace delivers a `KeyPress` whose key is
        // U+007F, so matching SwiftUI's own constant alone silently misses the
        // key it names. Measured on macOS 15; the erase key did nothing until
        // U+007F was added. Covered by `backspaceErasesWhicheverCharacterArrives`.
        case "0", "\u{08}", "\u{7F}", KeyEquivalent.deleteForward.character:
            return .erase
        case "n", "N":
            return .toggleNotes
        case KeyEquivalent.escape.character:
            return .deselect
        case KeyEquivalent.return.character, KeyEquivalent.space.character:
            return .confirm
        case KeyEquivalent.upArrow.character:
            return .move(.up)
        case KeyEquivalent.downArrow.character:
            return .move(.down)
        case KeyEquivalent.leftArrow.character:
            return .move(.left)
        case KeyEquivalent.rightArrow.character:
            return .move(.right)
        default:
            return nil
        }
    }
}

/// Routes hardware keys into a puzzle.
///
/// The handler is a closure rather than a `KakuroGame` because the tutorial does
/// not drive its game directly: its digits have to pass through `TutorialEngine`,
/// which is what the lesson script watches. A modifier that took a game would
/// quietly bypass the lesson.
#if os(visionOS)
private struct PuzzleKeyboard: ViewModifier {
    let handle: (PuzzleKeyCommand) -> Void

    @FocusState private var focused: Bool

    func body(content: Content) -> some View {
        content
            .focusable()
            // The whole board is one focus target, so the system ring would draw
            // a rectangle around the entire screen.
            .focusEffectDisabled()
            .focused($focused)
            .onAppear { focused = true }
            .onKeyPress(phases: [.down, .repeat]) { press in
                guard let command = PuzzleKeyCommand.from(key: press.key,
                                                          modifiers: press.modifiers) else {
                    return .ignored
                }
                // A held key that does not repeat is still ours: swallowed,
                // or the system answers each repeat with its error beep.
                if press.phase == .down || command.repeats { handle(command) }
                return .handled
            }
    }
}
#endif

#if os(iOS)
import UIKit
import GameController

extension PuzzleKeyCommand {
    /// The same mapping from a physical key, for the UIKit path.
    ///
    /// Digits go by key position, not by character: on AZERTY the number row
    /// types symbols unless Shift is held, and a character match typed
    /// nothing. The number pad counts too. Undo and Notes stay with the
    /// character, because Z and N are letters and move with the layout.
    static func from(usage: UIKeyboardHIDUsage, characters: String,
                     modifiers: UIKeyModifierFlags) -> PuzzleKeyCommand? {
        if modifiers.contains(.command) {
            return characters.lowercased() == "z" ? .undo : nil
        }
        guard !modifiers.contains(.control), !modifiers.contains(.alternate) else { return nil }

        let row = UIKeyboardHIDUsage.keyboard1.rawValue...UIKeyboardHIDUsage.keyboard9.rawValue
        let pad = UIKeyboardHIDUsage.keypad1.rawValue...UIKeyboardHIDUsage.keypad9.rawValue
        if row.contains(usage.rawValue) { return .digit(usage.rawValue - row.lowerBound + 1) }
        if pad.contains(usage.rawValue) { return .digit(usage.rawValue - pad.lowerBound + 1) }

        switch usage {
        case .keyboard0, .keypad0, .keyboardDeleteOrBackspace, .keyboardDeleteForward:
            return .erase
        case .keyboardEscape:
            return .deselect
        case .keyboardReturnOrEnter, .keypadEnter, .keyboardSpacebar:
            return .confirm
        case .keyboardUpArrow: return .move(.up)
        case .keyboardDownArrow: return .move(.down)
        case .keyboardLeftArrow: return .move(.left)
        case .keyboardRightArrow: return .move(.right)
        default:
            // Whatever has no position of its own goes by character: N, and
            // any key that arrives without a usable key code (a remapped or
            // synthesised key reports the character and little else).
            guard characters.count == 1, let character = characters.first else { return nil }
            return from(key: KeyEquivalent(character), modifiers: [])
        }
    }
}

/// Hardware keys on iPhone and iPad, without SwiftUI focus.
///
/// 1.2 used `PuzzleKeyboard` here as well. It works in every simulator and did
/// nothing on an iPad with a keyboard attached: `onKeyPress` only hears keys
/// while its view holds focus, the focus is asked for once in `onAppear`, and
/// when that request is not granted nothing asks again and nothing says so.
/// A first responder is not subject to any of that. UIKit hands every key
/// press to it directly, so this view takes first responder and takes it back
/// whenever it could have been lost.
private struct KeyCatcher: UIViewRepresentable {
    let handle: (PuzzleKeyCommand) -> Void

    func makeUIView(context: Context) -> KeyCatcherView { KeyCatcherView() }

    func updateUIView(_ view: KeyCatcherView, context: Context) {
        view.handle = handle
        // Every redraw of the screen is a chance to take the keys back.
        view.claim()
    }
}

final class KeyCatcherView: UIView {
    var handle: ((PuzzleKeyCommand) -> Void)?

    private var observers: [any NSObjectProtocol] = []
    private var repeating: Task<Void, Never>?
    private var repeatingKey: UIKeyboardHIDUsage?

    override var canBecomeFirstResponder: Bool { true }

    /// A sheet (the win sheet, the paywall, a clue's combinations in a
    /// compact window) is over the board. Its keys are not the board's.
    private var isCovered: Bool {
        window?.rootViewController?.presentedViewController != nil
    }

    func claim() {
        guard window != nil, !isFirstResponder, !isCovered else { return }
        becomeFirstResponder()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        stopRepeating()
        guard window != nil else { return }
        // Coming back to the app, the window becoming key, and a keyboard
        // being connected after the board is already up.
        for name in [UIScene.didActivateNotification, UIWindow.didBecomeKeyNotification,
                     .GCKeyboardDidConnect] {
            observers.append(NotificationCenter.default.addObserver(
                forName: name, object: nil, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.claim() }
                })
        }
        // Next turn of the run loop: the view is in the window now, but the
        // window may not have finished becoming key.
        Task { @MainActor [weak self] in self?.claim() }
    }

    override func resignFirstResponder() -> Bool {
        stopRepeating()
        return super.resignFirstResponder()
    }

    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        var passed: Set<UIPress> = []
        for press in presses {
            guard !isCovered, let key = press.key,
                  let command = PuzzleKeyCommand.from(
                    usage: key.keyCode, characters: key.charactersIgnoringModifiers,
                    modifiers: key.modifierFlags) else {
                passed.insert(press)
                continue
            }
            handle?(command)
            if command.repeats { startRepeating(command, key: key.keyCode) }
        }
        // Everything that is not the board's goes on up the chain: system
        // shortcuts, the menu bar, Tab.
        if !passed.isEmpty { super.pressesBegan(passed, with: event) }
    }

    override func pressesEnded(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        stopRepeating(ifIn: presses)
        super.pressesEnded(presses, with: event)
    }

    override func pressesCancelled(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        stopRepeating(ifIn: presses)
        super.pressesCancelled(presses, with: event)
    }

    // `pressesBegan` fires once per press, so travel repeats on a timer of
    // its own, at about the system's rate.
    private func startRepeating(_ command: PuzzleKeyCommand, key: UIKeyboardHIDUsage) {
        stopRepeating()
        repeatingKey = key
        repeating = Task { @MainActor [weak self] in
            guard (try? await Task.sleep(for: .milliseconds(400))) != nil else { return }
            while !Task.isCancelled {
                self?.handle?(command)
                guard (try? await Task.sleep(for: .milliseconds(80))) != nil else { return }
            }
        }
    }

    private func stopRepeating(ifIn presses: Set<UIPress>) {
        if presses.contains(where: { $0.key?.keyCode == repeatingKey }) { stopRepeating() }
    }

    private func stopRepeating() {
        repeating?.cancel()
        repeating = nil
        repeatingKey = nil
    }
}
#endif

extension View {
    /// No-op on tvOS, and that is the whole point.
    ///
    /// `PuzzleKeyboard` makes the entire screen one focusable item and disables
    /// the focus effect. That is visionOS only now: iOS takes its keys through
    /// `KeyCatcher` and the Mac through `MacKeyMonitor`, because SwiftUI focus
    /// dropped the keys on both. On
    /// tvOS the focus engine IS the cursor, so a single screen-sized focus
    /// target leaves the remote with nowhere to go and the board unreachable.
    @ViewBuilder
    func puzzleKeyboard(_ handle: @escaping (PuzzleKeyCommand) -> Void) -> some View {
        #if os(tvOS)
        self
        #elseif os(iOS)
        background(KeyCatcher(handle: handle).frame(width: 0, height: 0)
            .accessibilityHidden(true))
        #elseif os(macOS)
        modifier(MacKeyMonitor(handle: handle))
        #else
        modifier(PuzzleKeyboard(handle: handle))
        #endif
    }
}

#if os(macOS)
import AppKit

extension PuzzleKeyCommand {
    /// The same mapping from an `NSEvent`: arrows, the delete keys, Escape and
    /// Return by key code, everything else through `from(key:modifiers:)`.
    static func from(macKeyCode keyCode: UInt16, characters: String,
                     flags: NSEvent.ModifierFlags) -> PuzzleKeyCommand? {
        var modifiers: EventModifiers = []
        if flags.contains(.command) { modifiers.insert(.command) }
        if flags.contains(.control) { modifiers.insert(.control) }
        if flags.contains(.option) { modifiers.insert(.option) }
        if flags.contains(.shift) { modifiers.insert(.shift) }
        let plain = modifiers.isDisjoint(with: [.command, .control, .option])
        switch keyCode {
        case 126: return plain ? .move(.up) : nil
        case 125: return plain ? .move(.down) : nil
        case 123: return plain ? .move(.left) : nil
        case 124: return plain ? .move(.right) : nil
        case 51, 117: return plain ? .erase : nil
        case 53: return plain ? .deselect : nil
        case 36, 76: return plain ? .confirm : nil
        default: break
        }
        guard characters.count == 1, let character = characters.first else { return nil }
        return from(key: KeyEquivalent(character), modifiers: modifiers)
    }
}

/// Hardware keys on the Mac, read from the window's event stream.
///
/// `PuzzleKeyboard` (SwiftUI focus) is what shipped in 1.2. Numeriqo measured
/// the same approach doing nothing on the Mac: focus set in `onAppear` lands
/// before the window is key, and a click on the board or the pad never puts
/// it back. The iPad failed the same way (see `KeyCatcher`). A local monitor
/// sees every key press in the app, so it is scoped to this board's window,
/// stands down while a sheet is attached, and leaves text fields alone.
private struct MacKeyMonitor: ViewModifier {
    let handle: (PuzzleKeyCommand) -> Void
    @State private var monitor: Any?
    @State private var window: NSWindow?

    func body(content: Content) -> some View {
        content
            .background(WindowReader(window: $window).frame(width: 0, height: 0))
            .onAppear {
                guard monitor == nil else { return }
                monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                    guard let window, event.window === window, window.attachedSheet == nil,
                          !(window.firstResponder is NSTextView),
                          let command = PuzzleKeyCommand.from(
                            macKeyCode: event.keyCode,
                            characters: event.charactersIgnoringModifiers ?? "",
                            flags: event.modifierFlags)
                    else { return event }
                    // A held arrow repeats; a held digit would enter and clear.
                    if event.isARepeat, !command.repeats { return nil }
                    MainActor.assumeIsolated { handle(command) }
                    return nil
                }
            }
            .onDisappear {
                if let monitor { NSEvent.removeMonitor(monitor) }
                monitor = nil
            }
    }
}

/// Reports the `NSWindow` a view sits in (nil until it is in one).
private struct WindowReader: NSViewRepresentable {
    @Binding var window: NSWindow?

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { window = view.window }
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {
        if view.window !== window {
            DispatchQueue.main.async { window = view.window }
        }
    }
}
#endif
