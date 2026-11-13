import SwiftUI

/// The Kakuro grid. GeometryReader computes a cell size that fits the
/// available space; cells render by kind (block / clue / white).
struct BoardView: View {
    let game: KakuroGame
    /// Cells to emphasize (hints, tutorial highlights).
    var highlighted: Set<GridPosition> = []
    /// Cells recently completed, for the run sweep (position → stagger index).
    var sweep: [GridPosition: Int] = [:]
    /// The clue sweep, set once on the solving move. Nil everywhere else,
    /// including the lessons and a board that opens already solved.
    var winSweep: WinSweep? = nil
    var onTap: ((GridPosition) -> Void)? = nil
    /// VoiceOver, Switch Control and Voice Control: "Enter 5" and "Clear" on a
    /// cell without going to the pad. Nil (the lessons) offers no actions, so
    /// a lesson's input filter can't be walked around.
    var onAssistiveEdit: ((GridPosition, CellEdit) -> Void)? = nil
    /// tvOS: Select pressed on an already-focused white cell. The screen above
    /// decides what that opens, which keeps the tutorial's input filter intact.
    var onActivate: ((GridPosition) -> Void)? = nil

    @State private var appeared = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// tvOS only. The remote has no pointer, so the focus engine is the cursor:
    /// cells must be focusable or the board cannot be reached at all. Focus and
    /// selection are deliberately the same thing here. Keeping them apart would
    /// mean the player moves a focus ring, clicks to select, and only then
    /// enters a digit, which is one whole state more than a remote should ask
    /// for. Black cells are left unfocusable so the engine steps over them.
    @FocusState private var focusedCell: GridPosition?
    #if os(tvOS)
    /// The board is disabled while the digit chooser (or the pause screen) is
    /// over it, which takes focus off its cells. When it comes back the focus
    /// engine lands on whatever cell it likes, usually the first, and since
    /// focus is the selection the cursor jumped back to the top-left after
    /// every digit. The selection at the moment of disabling is put back.
    @Environment(\.isEnabled) private var isEnabled
    @State private var resumeCell: GridPosition?
    #endif

    var body: some View {
        GeometryReader { proxy in
            let dimension = CGFloat(max(game.puzzle.rows, game.puzzle.cols))
            let gap: CGFloat = 1
            // Capped, because a Mac window has no natural width the way a phone
            // does, and a maximised one would otherwise give 9 cells the full
            // height of a 27-inch display.
            //
            // The cap is deliberately loose. At 64 it bound at the default
            // window size, so the board stopped growing while there was still
            // room and left a band of dead space under it. At 88 the ordinary
            // case is limited by the space available, the way it is on a phone,
            // and the cap only steps in once the window is genuinely large.
            let fitted = ((min(proxy.size.width, proxy.size.height)
                           - gap * (dimension - 1)) / dimension).rounded(.down)
            let cellSize = min(fitted, Metrics.cellCap)
            let boardWidth = cellSize * CGFloat(game.puzzle.cols) + gap * (CGFloat(game.puzzle.cols) - 1)
            let boardHeight = cellSize * CGFloat(game.puzzle.rows) + gap * (CGFloat(game.puzzle.rows) - 1)

            VStack(spacing: gap) {
                ForEach(0..<game.puzzle.rows, id: \.self) { row in
                    HStack(spacing: gap) {
                        ForEach(0..<game.puzzle.cols, id: \.self) { col in
                            let pos = GridPosition(row: row, col: col)
                            cell(at: pos, size: cellSize)
                                .opacity(appeared || reduceMotion ? 1 : 0)
                                .offset(y: appeared || reduceMotion ? 0 : 10)
                                .animation(
                                    reduceMotion ? nil : Motion.boardEntrance.delay(
                                        Double(row + col) * Motion.boardEntranceStagger),
                                    value: appeared)
                        }
                    }
                }
            }
            .frame(width: boardWidth, height: boardHeight)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            #if os(tvOS)
            // tvOS renders dark, where `block` and `paper` sit close enough that
            // the board loses its silhouette and reads as a hole in the screen.
            // An outline gives it an edge to sit inside.
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .inset(by: -2)
                    .stroke(Theme.hairline, lineWidth: 3)
                    .frame(width: boardWidth, height: boardHeight)
            }
            #endif
        }
        .aspectRatio(CGFloat(game.puzzle.cols) / CGFloat(game.puzzle.rows), contentMode: .fit)
        .onAppear {
            appeared = true
            #if os(tvOS)
            // Land on a real square rather than wherever the focus engine
            // happens to start. A board that opens with nothing focused makes
            // the first press of the remote feel like it did nothing.
            focusedCell = game.selected ?? game.puzzle.whitePositions.min()
            #endif
        }
        #if os(tvOS)
        // Moving focus IS moving the selection. Guarded on whiteness because the
        // clue cells are focusable too, and landing on one should not clear a
        // selection the player is working with.
        .onChange(of: focusedCell) { _, pos in
            guard let pos, game.puzzle.cells[pos.row][pos.col].isWhite else { return }
            game.selected = pos
        }
        // And the other way: a lesson step moves the selection onto the cell
        // it wants filled. Without this the ring jumped there while focus
        // stayed behind, and the next press of Select entered the digit
        // wherever focus was, which the lesson then rejected.
        .onChange(of: game.selected) { _, pos in
            guard let pos, pos != focusedCell else { return }
            focusedCell = pos
        }
        .onChange(of: isEnabled) { _, enabled in
            if !enabled {
                resumeCell = game.selected
            } else if let cell = resumeCell {
                resumeCell = nil
                // After the focus engine's own pick on re-enabling, or that
                // pick lands second and wins.
                Task { @MainActor in focusedCell = cell }
            }
        }
        #endif
    }

    @ViewBuilder
    private func cell(at pos: GridPosition, size: CGFloat) -> some View {
        switch game.puzzle.cells[pos.row][pos.col] {
        case .block:
            Rectangle()
                .fill(Theme.block)
                .frame(width: size, height: size)
        case .clue(let across, let down):
            #if os(tvOS)
            // Not a focus stop. Making every clue focusable doubled the number
            // of presses needed to cross the board, and the remote has to travel
            // far enough already. The combinations a clue would have shown are
            // still reachable through the hint button.
            ClueCellView(across: across, down: down, size: size,
                         acrossLight: winDelay(winSweep?.acrossStep[pos]),
                         downLight: winDelay(winSweep?.downStep[pos]))
            #else
            reachable(pos) {
                ClueCellView(across: across, down: down, size: size,
                             runs: game.puzzle.runs.filter { $0.clueCell == pos },
                             acrossLight: winDelay(winSweep?.acrossStep[pos]),
                             downLight: winDelay(winSweep?.downStep[pos]))
            } activate: {
                (onTap ?? { game.tap($0) })(pos)
            }
            #endif
        case .white:
            reachable(pos) {
                WhiteCellView(
                    game: game,
                    position: pos,
                    size: size,
                    isHighlighted: highlighted.contains(pos),
                    sweepIndex: sweep[pos],
                    winDelay: winDelay(winSweep?.cellStep[pos]),
                    onAssistiveEdit: onAssistiveEdit
                )
            } activate: {
                #if os(tvOS)
                // Focus already selected this cell, so Select means "enter a
                // digit here", not "select". Routing it through `game.tap`
                // would toggle the selection straight back off.
                onActivate?(pos)
                #else
                (onTap ?? { game.tap($0) })(pos)
                #endif
            }
        }
    }

    /// Seconds after the solving move at which a cell or sum lights, or nil
    /// when there is no win (or no run behind that half of a clue). Reduce
    /// Motion collapses the wave: everything fades together, nothing travels.
    private func winDelay(_ step: Int?) -> TimeInterval? {
        guard let winSweep, let step else { return nil }
        return reduceMotion ? 0 : winSweep.delay(step)
    }

    /// Wraps a cell so it can be reached by whatever input the platform has.
    ///
    /// A tap gesture is enough where there is a finger or a pointer. On tvOS
    /// there is neither, so the cell has to be a real focusable control or the
    /// focus engine will not visit it and the board is inert.
    @ViewBuilder
    private func reachable<Content: View>(_ pos: GridPosition,
                                          @ViewBuilder content: () -> Content,
                                          activate: @escaping () -> Void) -> some View {
        #if os(tvOS)
        // A focusable view rather than a Button. A Button drags the system focus
        // treatment along with it: even with `.plain` and `.focusEffectDisabled`
        // a white halo kept bleeding out past the grid and tearing a hole in the
        // board. A plain focusable view has no chrome to suppress, and on tvOS
        // `onTapGesture` is what the Select button fires.
        content()
            .contentShape(Rectangle())
            .focusable(true)
            .focused($focusedCell, equals: pos)
            .onTapGesture(perform: activate)
        #elseif os(visionOS)
        // Vision Pro has no cursor either: the gaze highlight is how a player
        // sees which cell a pinch will land on. Square, to match the cell.
        content()
            .contentShape(Rectangle())
            .contentShape(.hoverEffect, Rectangle())
            .hoverEffect(.highlight)
            .onTapGesture(perform: activate)
        #else
        content()
            .contentShape(Rectangle())
            .onTapGesture(perform: activate)
        #endif
    }
}

/// Clue cell: the app's signature element. A fine diagonal splits the cell;
/// the across sum sits top-right, the down sum bottom-left.
struct ClueCellView: View {
    let across: Int?
    let down: Int?
    let size: CGFloat
    /// The runs this clue heads, for VoiceOver. Empty in previews.
    var runs: [Run] = []
    /// Win sweep: seconds until each sum lights, nil when it never does.
    var acrossLight: TimeInterval? = nil
    var downLight: TimeInterval? = nil

    var body: some View {
        ZStack {
            Rectangle().fill(Theme.block)
            DiagonalLine()
                .stroke(Theme.clueText.opacity(0.45), lineWidth: 0.8)
                .padding(size * 0.08)
            if let across {
                ClueSum(value: across, size: size, light: acrossLight)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .padding(.top, size * 0.08)
                    .padding(.trailing, size * 0.10)
            }
            if let down {
                ClueSum(value: down, size: size, light: downLight)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                    .padding(.bottom, size * 0.08)
                    .padding(.leading, size * 0.10)
            }
        }
        .frame(width: size, height: size)
        .accessibilityElement()
        .accessibilityLabel(BoardSpeech.clueLabel(across: across, down: down, runs: runs))
        .accessibilityAddTraits(runs.isEmpty ? [] : .isButton)
        .accessibilityHint(runs.isEmpty ? "" : "Shows the digit sets that still fit")
    }
}

/// One sum on a clue cell. On a win it lights as the sweep completes its run:
/// a solved-tint lozenge swells behind the numeral and fades, the numeral
/// pops a little. Reduce Motion keeps the colour and drops the pop.
private struct ClueSum: View {
    let value: Int
    let size: CGFloat
    let light: TimeInterval?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // Read here: the animator's content closure is Sendable.
        let pop: CGFloat = reduceMotion ? 0 : 0.22
        let pad = size * 0.04
        let corner = size * 0.08
        return Text("\(value)")
            .font(Theme.clueFont(size: size * 0.30))
            .foregroundStyle(Theme.clueText)
            .keyframeAnimator(initialValue: 0.0, trigger: light != nil) { content, glow in
                content
                    .padding(.horizontal, pad)
                    .background(
                        RoundedRectangle(cornerRadius: corner, style: .continuous)
                            .fill(Theme.complete.opacity(glow * 0.9)))
                    .scaleEffect(1 + pop * glow)
                    .padding(.horizontal, -pad)
            } keyframes: { _ in
                KeyframeTrack {
                    LinearKeyframe(0.0, duration: light ?? 0)
                    CubicKeyframe(1.0, duration: Motion.winFlashUp)
                    CubicKeyframe(0.0, duration: Motion.winFlashDown)
                }
            }
    }
}

nonisolated struct DiagonalLine: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        return path
    }
}

/// White cell: entry digit, notes, selection and relation washes.
struct WhiteCellView: View {
    let game: KakuroGame
    let position: GridPosition
    let size: CGFloat
    let isHighlighted: Bool
    let sweepIndex: Int?
    /// Win sweep: seconds until this cell flashes, nil when there is no win.
    var winDelay: TimeInterval? = nil
    var onAssistiveEdit: ((GridPosition, CellEdit) -> Void)? = nil

    @State private var entryScale: CGFloat = 1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var entry: Int? { game.board.entry(at: position) }
    private var isSelected: Bool { game.selected == position }
    private var isRelated: Bool {
        guard let selected = game.selected, selected != position else { return false }
        return game.puzzle.runs(containing: selected)
            .contains { $0.cells.contains(position) }
    }
    private var isDimmed: Bool {
        guard let digit = game.highlightedDigit else { return false }
        return game.isImpossible(digit: digit, at: position)
    }

    var body: some View {
        ZStack {
            Rectangle().fill(background)
            // Always in the tree: a keyframe animator plays when its trigger
            // changes, so one inserted with the win already set never would.
            winTint
            if let entry {
                Text("\(entry)")
                    .font(Theme.digitFont(size: size * 0.52))
                    .foregroundStyle(Theme.ink)
                    .scaleEffect(entryScale)
            } else {
                NotesGridView(notes: game.board.notes(at: position), size: size)
            }
        }
        .frame(width: size, height: size)
        .overlay {
            Rectangle().strokeBorder(Theme.cellEdge, lineWidth: 1)
        }
        .overlay {
            if isSelected {
                // On tvOS this ring is the cursor, seen from across a room, so
                // it is drawn far heavier than the 2pt hairline a phone needs.
                RoundedRectangle(cornerRadius: 2)
                    .stroke(Theme.indigo, lineWidth: Metrics.selectionRing)
            }
        }
        .opacity(isDimmed ? 0.35 : 1)
        .animation(Motion.selection, value: isSelected)
        .animation(Motion.noteFlip, value: isDimmed)
        // Stagger the completion wash along the run so it reads as a sweep.
        .animation(Motion.runComplete.delay(Double(sweepIndex ?? 0) * Motion.runCompleteStagger),
                   value: sweepIndex)
        .onChange(of: entry) { old, new in
            guard new != nil, old != new, !reduceMotion else { return }
            entryScale = 1.12
            withAnimation(Motion.digitEntry) { entryScale = 1 }
        }
        .accessibilityElement()
        .accessibilityLabel(BoardSpeech.position(position).capitalizedFirst)
        .accessibilityValue(BoardSpeech.cellValue(game, at: position))
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityHint(isSelected ? "" : "Double-tap to select it for the number pad")
        .accessibilityActions {
            if let onAssistiveEdit {
                ForEach(1...9, id: \.self) { digit in
                    Button(game.notesMode ? "Note \(digit)" : "Enter \(digit)") {
                        onAssistiveEdit(position, .digit(digit))
                    }
                }
                if entry != nil || !game.board.notes(at: position).isEmpty {
                    Button("Clear") { onAssistiveEdit(position, .clear) }
                }
            }
        }
    }

    /// The cell's part in the clue sweep: a flash of the solved tint as the
    /// wave passes, settling to a faint wash that stays under the win sheet.
    /// The settle is its own layer with a plain delayed animation, so the end
    /// state does not depend on what a keyframe animator holds once it ends.
    private var winTint: some View {
        let delay = winDelay ?? 0
        return ZStack {
            Rectangle()
                .fill(Theme.complete)
                .keyframeAnimator(initialValue: 0.0, trigger: winDelay != nil) { content, flash in
                    content.opacity(flash)
                } keyframes: { _ in
                    KeyframeTrack {
                        LinearKeyframe(0.0, duration: delay)
                        CubicKeyframe(Motion.winFlashPeak, duration: Motion.winFlashUp)
                        CubicKeyframe(0.0, duration: Motion.winFlashDown)
                    }
                }
            Rectangle()
                .fill(Theme.complete)
                .opacity(winDelay != nil ? Motion.winRestTint : 0)
                .animation(Motion.winSettle.delay(delay + Motion.winFlashUp),
                           value: winDelay != nil)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var background: Color {
        if sweepIndex != nil { return Theme.complete.opacity(0.25) }
        if isHighlighted { return Theme.indigoWash }
        if isSelected { return Theme.indigoWash }
        if isRelated { return Theme.indigoWash.opacity(0.5) }
        return Theme.surface
    }
}

/// An edit made from a cell's accessibility actions.
enum CellEdit: Equatable {
    case digit(Int)
    case clear
}

extension String {
    /// "row 2, column 3" → "Row 2, column 3".
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}

/// 3x3 pencil-note layout, digits in fixed positions.
struct NotesGridView: View {
    let notes: Set<Int>
    let size: CGFloat

    var body: some View {
        if !notes.isEmpty {
            VStack(spacing: 0) {
                ForEach(0..<3, id: \.self) { row in
                    HStack(spacing: 0) {
                        ForEach(1...3, id: \.self) { col in
                            let digit = row * 3 + col
                            Text(notes.contains(digit) ? "\(digit)" : " ")
                                .font(Theme.noteFont(size: size * 0.2))
                                .foregroundStyle(Theme.inkSoft)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                    }
                }
            }
            .padding(size * 0.06)
        }
    }
}
