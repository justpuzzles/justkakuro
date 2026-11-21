import CoreGraphics

/// Where the play screen puts the board and its controls, from the window's
/// shape, its width class and the iPhone Duo's fold. Never from the device or
/// its orientation: a portrait-only iPhone app can still be handed a
/// landscape window on the Duo's inner display, and an iPad split view is a
/// regular-width phone shape.
///
/// | Window | Board | Controls |
/// |---|---|---|
/// | Tall, compact (iPhone, Duo outer) | centred under the status row | 5-across pad |
/// | Tall, regular (iPad, Duo inner) | centred under the status row | combinations strip, 5-across pad with 54pt keys |
/// | Folded upright (tabletop) | fills the top half | status, strip and pad in the bottom half |
/// | Wide, regular (iPad, Mac, Duo inner) | leading | side column: status, combinations card, session card, 3×3 keypad with 62pt keys |
/// | Folded on its side (book) | fills the leading half | the side column fills the trailing half |
/// | Wide, compact | leading | status and 5-across pad, the old arrangement |
///
/// The board never sits across an active fold. A flat Duo's fold is inactive
/// and zero wide, so the flat layouts let the board cross the crease.
nonisolated struct GameLayout: Equatable {
    enum Controls: Equatable {
        /// The phone pad alone.
        case pad
        /// Combinations strip above the pad. `statusFirst` when the status
        /// row has moved below the fold with them.
        case stripAndPad(statusFirst: Bool)
        /// Status row and phone pad, beside the board in a wide compact window.
        case narrowColumn
        /// The wide regular column: status, combinations, session, keypad.
        case sideColumn
    }

    /// Board and controls side by side rather than stacked.
    let isWide: Bool
    /// Between the board's region and the controls. Across a fold this is
    /// the fold's own band, so the two land on either side of it.
    let spacing: CGFloat
    let statusAboveBoard: Bool
    /// A fixed region for the board, set only when folded. Nil means the
    /// board takes whatever the controls leave.
    let boardRegion: CGSize?
    let controls: Controls
    /// Width cap for stacked controls.
    let controlsWidth: CGFloat?
    /// Width of the wide layouts' side column.
    let columnWidth: CGFloat?
    /// Keeps a wide window's two halves together instead of drifting to
    /// opposite edges. 1120 minus the column and spacing leaves the board
    /// just past what a small board can use at the 88pt cell cap.
    let maxWidth: CGFloat?

    /// Stacked controls on a regular-width tall window: the strip and the
    /// pad run the width of the Duo's inner display (669pt less margins).
    static let tallControlsWidth: CGFloat = 640

    init(size: CGSize, fold: ActiveFold?, regular: Bool) {
        let fold = regular ? fold : nil

        if let fold, fold.isHorizontal {
            // Tabletop. The board keeps its place at the top and only shrinks;
            // status, combinations and pad stay together under the fold.
            isWide = false
            spacing = fold.frame.height
            statusAboveBoard = false
            boardRegion = CGSize(width: size.width, height: max(fold.frame.minY, 0))
            controls = .stripAndPad(statusFirst: true)
            controlsWidth = Self.tallControlsWidth
            columnWidth = nil
            maxWidth = nil
        } else if let fold {
            // Book. The board fills the leading half; the column the trailing.
            isWide = true
            spacing = fold.frame.width
            statusAboveBoard = false
            boardRegion = CGSize(width: max(fold.frame.minX, 0), height: size.height)
            controls = .sideColumn
            controlsWidth = nil
            columnWidth = min(max(size.width - fold.frame.maxX, 0), 360)
            maxWidth = nil
        } else if size.width > size.height {
            isWide = true
            spacing = 32
            statusAboveBoard = false
            boardRegion = nil
            controlsWidth = nil
            maxWidth = 1120
            if regular {
                controls = .sideColumn
                columnWidth = min(max(min(size.width, 1120) * 0.3, 240), 340)
            } else {
                controls = .narrowColumn
                columnWidth = nil
            }
        } else {
            isWide = false
            spacing = 12
            statusAboveBoard = true
            boardRegion = nil
            controls = regular ? .stripAndPad(statusFirst: false) : .pad
            controlsWidth = regular ? Self.tallControlsWidth : nil
            columnWidth = nil
            maxWidth = nil
        }
    }
}
