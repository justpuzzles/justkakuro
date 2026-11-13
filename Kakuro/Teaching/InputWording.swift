import Foundation

/// The verb for pressing a control in instructions. There is nothing to tap
/// on a television and on a Mac you click, so copy that says "Tap Apply"
/// reads wrong on two of the four platforms the app ships on.
///
/// Vision Pro keeps "tap": that is Apple's own word for look-and-pinch.
nonisolated enum InputWording {
    #if os(tvOS)
    static let press = "Select"
    #elseif os(macOS)
    static let press = "Click"
    #else
    static let press = "Tap"
    #endif

    /// Mid-sentence form: "If you were charged, tap Restore purchases."
    static var pressLowercased: String { press.lowercased() }

    /// How to place a digit the lesson has just named.
    static func placeDigit(_ digit: Int) -> String {
        #if os(tvOS)
        "Press Select on it and choose \(digit)."
        #elseif os(macOS)
        "Click \(digit) on the pad, or type it, to place it."
        #else
        "Tap the pad to place it."
        #endif
    }

    /// Clue cells open their combinations with a tap or a click. On tvOS they
    /// are not focus stops (BoardView), so the advice is left out there rather
    /// than promising something the remote cannot do.
    static var cluesOpen: Bool {
        #if os(tvOS)
        false
        #else
        true
        #endif
    }
}
