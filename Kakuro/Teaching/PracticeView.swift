import SwiftUI

/// A drill: solve a small board built around one technique. Solving without
/// hints advances mastery.
struct PracticeView: View {
    let technique: Technique
    @Environment(MasteryTracker.self) private var mastery
    @Environment(EntitlementStore.self) private var entitlements
    @Environment(PaywallPresenter.self) private var paywall
    @Environment(\.dismiss) private var dismiss

    @State private var game: KakuroGame?
    @State private var usedHint = false
    @State private var hint: Hint?
    @State private var hintEngine = HintEngine()
    @State private var variant: UInt64 = 0
    @State private var fraction: Double = 0
    @State private var startedAt = Date.now
    #if os(tvOS)
    /// tvOS only: Select on a focused cell opens the digit chooser.
    @State private var choosingDigit = false
    #endif

    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()
            if !entitlements.isUnlocked {
                LockedFeatureView(feature: .practiceDrills)
            } else if let game {
                drillBody(game)
            } else {
                PuzzleLoadingView(fraction: fraction, startedAt: startedAt) { dismiss() }
            }
        }
        .navigationTitle(technique.displayName)
        .navigationTitleDisplay(.inline)
        .swipeBackDisabled()
        .puzzleKeyboard { command in
            // Keys do nothing while the drill is still being generated, or when
            // the screen is showing the paywall instead of a board.
            guard let game else { return }
            game.handle(command)
            if case .digit = command { Haptics.tap() }
        }
        .task(id: variant) {
            // Guard before generating: a drill search is expensive, and this
            // route can be reached with a stale path after a refund.
            guard entitlements.isUnlocked else { return }
            game = nil
            usedHint = false
            hint = nil
            #if os(tvOS)
            choosingDigit = false
            #endif
            fraction = 0
            startedAt = .now
            let v = variant
            let generated = await buildDrill(variant: v)
            guard let generated else { return }   // cancelled; the view is leaving
            game = KakuroGame(puzzle: generated)
        }
    }

    /// Runs the drill search on a detached task whose cancellation actually
    /// reaches the generator, so backing out stops the work instead of leaving
    /// it to run on invisibly.
    private func buildDrill(variant: UInt64) async -> GeneratedPuzzle? {
        let technique = self.technique
        let (stream, continuation) = AsyncStream.makeStream(
            of: Double.self, bufferingPolicy: .bufferingNewest(1))
        let task = Task.detached(priority: .userInitiated) { () -> GeneratedPuzzle? in
            let control = KakuroGenerator.Control(
                isCancelled: { Task.isCancelled },
                onProgress: { continuation.yield($0) })
            let drill = PracticeDrills.drillPuzzle(for: technique, variant: variant,
                                                   control: control)
            continuation.finish()
            return Task.isCancelled ? nil : drill
        }
        let watcher = Task { @MainActor in
            for await value in stream { fraction = max(fraction, value) }
        }
        defer { watcher.cancel() }
        return await withTaskCancellationHandler {
            await task.value
        } onCancel: {
            task.cancel()
        }
    }

    private func drillBody(_ game: KakuroGame) -> some View {
        ZStack {
            VStack(spacing: 14) {
                Text(TechniqueContent.rule(for: technique))
                    .font(.footnote)
                    .foregroundStyle(Theme.inkSoft)
                    .frame(maxWidth: .infinity, alignment: .leading)
                #if os(tvOS)
                // No keypad on a television, as in GameView: focus is the
                // selection there, so walking down to a keypad under the board
                // re-selected the bottom cell on the way, and every digit landed
                // in the wrong square. Select opens the chooser instead.
                BoardView(game: game, highlighted: hintCells,
                          onActivate: { _ in choosingDigit = true })
                    .disabled(choosingDigit || game.phase == .won)
                Text(game.selected == nil
                     ? "Move with the remote to pick a square"
                     : "Press Select to enter a digit")
                    .font(.title3)
                    .foregroundStyle(Theme.inkSoft)
                #else
                BoardView(game: game, highlighted: hintCells)
                Spacer(minLength: 0)
                NumberPadView(game: game)
                #endif
            }
            .padding(16)
            // Match every other screen: without this the pad stretches
            // across a 13-inch iPad, giving ~190pt digit keys.
            .frame(maxWidth: Metrics.column)
            .frame(maxWidth: .infinity)
            #if os(tvOS)
            if choosingDigit {
                Color.black.opacity(0.45).ignoresSafeArea()
                DigitChooser(
                    notesMode: game.notesMode,
                    canErase: game.selected.map { game.board.entry(at: $0) != nil
                        || !game.board.notes(at: $0).isEmpty } ?? false,
                    canUndo: game.canUndo,
                    handle: { game.handle($0) },
                    onHint: { requestHint(game) },
                    onAutoNotes: { game.fillAutoNotes() },
                    close: { choosingDigit = false })
                .transition(.scale(scale: 0.92).combined(with: .opacity))
            }
            #endif
        }
        #if os(tvOS)
        .animation(Motion.overlay, value: choosingDigit)
        #else
        // A toolbar is a focus trap on tvOS (see GameView); Hint is in the
        // chooser there.
        .toolbar {
            ToolbarItem(placement: .primaryTrailing) {
                Button {
                    requestHint(game)
                } label: {
                    Image(systemName: "lightbulb")
                }
                .accessibilityLabel("Hint")
            }
        }
        #endif
        #if os(macOS)
        .focusedSceneValue(\.undoAction,
                           BoardAction(enabled: game.phase == .playing && game.canUndo) {
                               game.undo()
                           })
        .focusedSceneValue(\.hintAction,
                           BoardAction(enabled: game.phase == .playing) { requestHint(game) })
        .focusedSceneValue(\.notesAction,
                           BoardAction(enabled: game.phase == .playing, isOn: game.notesMode) {
                               game.notesMode.toggle()
                           })
        #endif
        .safeAreaInset(edge: .bottom) {
            if let hint {
                HintBanner(hint: hint) {
                    usedHint = true
                    self.hint = hintEngine.escalate(hint, for: game, mastery: mastery)
                } onApply: {
                    game.apply(hint.application)
                    self.hint = nil
                } onDismiss: {
                    self.hint = nil
                } onUnlock: {
                    paywall.present(.teachingHints)
                }
                .padding(.horizontal, 16)
                #if os(tvOS)
                // Its own section, so focus can leave the banner for the board.
                .focusSection()
                #endif
            }
        }
        .onChange(of: game.phase) { _, phase in
            guard phase == .won else { return }
            mastery.recordDrillCompleted(technique, unaided: !usedHint)
            Haptics.win()
        }
        .overlay {
            if game.phase == .won {
                drillWonOverlay
            }
        }
    }

    /// The first hint, or the next rung of the one showing. Any hint makes
    /// the drill aided.
    private func requestHint(_ game: KakuroGame) {
        guard game.phase == .playing else { return }
        usedHint = true
        hint = hint.map { hintEngine.escalate($0, for: game, mastery: mastery) }
            ?? hintEngine.hint(for: game, mastery: mastery)
    }

    private var hintCells: Set<GridPosition> {
        hint?.visibleCells ?? []
    }

    private var drillWonOverlay: some View {
        ZStack {
            Theme.paper.opacity(0.95).ignoresSafeArea()
            VStack(spacing: 16) {
                Text(usedHint ? "Solved" : "Solved unaided")
                    .font(Theme.heading)
                    .foregroundStyle(Theme.ink)
                let record = mastery.record(for: technique)
                Text("\(record.unaidedUses)/\(MasteryTracker.learnedThreshold) unaided toward Learned")
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkSoft)
                HStack(spacing: 12) {
                    Button {
                        variant += 1
                    } label: {
                        Text("Another drill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.paper)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 11)
                            .background(Capsule().fill(Theme.indigo))
                    }
                    .buttonStyle(.kakuro)
                    Button {
                        dismiss()
                    } label: {
                        Text("Done")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Theme.indigo)
                    }
                }
            }
            .padding(24)
        }
    }
}
