import SwiftUI

struct ContentView: View {
    @Environment(ProgressStore.self) private var progress
    @Environment(PuzzleCache.self) private var cache
    @Environment(PaywallPresenter.self) private var paywall

    @State private var path: [Route] = Self.initialPath

    private static var initialPath: [Route] {
        #if DEBUG
        if let scene = ScreenshotScene.current { return scene.initialPath }
        #endif
        return []
    }

    var body: some View {
        NavigationStack(path: $path) {
            HomeView(path: $path)
                .navigationDestination(for: Route.self) { route in
                    destination(for: route)
                }
        }
        .tint(Theme.indigo)
        // One paywall for the whole app, rooted above the NavigationStack so it
        // presents identically from Home and from any pushed destination.
        .sheet(item: Binding(get: { paywall.context },
                             set: { if $0 == nil { paywall.dismiss() } })) { context in
            PaywallView(context: context)
        }
        // No launch-time prewarm: HomeView warms the key its pickers point at,
        // restored from the last game played. Warming (.small, *) here bought
        // almost nothing — small boards generate in ~0.03s — while every medium
        // and large key stayed cold.
    }

    @ViewBuilder
    private func destination(for route: Route) -> some View {
        switch route {
        case .game(let size, let difficulty):
            GameLoaderView(size: size, difficulty: difficulty)
        case .daily(let day):
            GameLoaderView(daily: day)
        case .resume(let slot):
            ResumeGameView(slot: slot)
        case .tutorial(let technique):
            TutorialView(technique: technique)
        case .practice(let technique):
            PracticeView(technique: technique)
        case .learn:
            LearnMenuView(path: $path)
        case .practiceMenu:
            PracticeMenuView(path: $path)
        case .stats:
            StatsView()
        case .settings:
            SettingsView()
        }
    }
}

/// Waits for the puzzle cache (usually instant), then hosts the game.
struct GameLoaderView: View {
    let size: BoardSize
    let difficulty: Difficulty
    /// Set for a daily: the cache key carries the day's seed, and the game
    /// carries the day so the win counts for the streak.
    let dailyKey: DayKey?

    init(size: BoardSize, difficulty: Difficulty) {
        self.size = size
        self.difficulty = difficulty
        self.dailyKey = nil
    }

    init(daily day: DayKey) {
        let spec = DailySeed.spec(for: day)
        self.size = spec.size
        self.difficulty = spec.difficulty
        self.dailyKey = day
    }
    @Environment(PuzzleCache.self) private var cache
    @Environment(ProgressStore.self) private var progress

    @Environment(\.dismiss) private var dismiss

    @State private var game: KakuroGame?
    @State private var fraction: Double = 0
    @State private var startedAt = Date.now

    var body: some View {
        Group {
            if let game {
                GameHostView(game: game)
            } else {
                PuzzleLoadingView(fraction: fraction, startedAt: startedAt) { dismiss() }
            }
        }
        .task {
            guard game == nil else { return }
            // Recorded before the await so a player who backgrounds during a
            // slow build still has their choice remembered next launch. The
            // *requested* difficulty, not the delivered band — generate returns
            // nearest-band on budget exhaustion, and persisting that would make
            // the picker silently jump.
            // A daily is not the player's choice, so it must not move the
            // pickers.
            if dailyKey == nil {
                progress.recordLastPlayed(size: size, difficulty: difficulty)
            }

            // Obtained synchronously, before the first suspension, so no
            // progress is missed and the entry cannot be rebuilt underneath us.
            let request = cache.request(dailyKey.map { .daily($0) } ?? .standard(size, difficulty))
            let watcher = Task { @MainActor in
                for await value in request.progress {
                    fraction = max(fraction, value)
                }
            }
            defer { watcher.cancel() }

            // nil means cancelled — this view is on its way out.
            guard let generated = await request.puzzle() else { return }
            let fresh = KakuroGame(puzzle: generated, requestedDifficulty: difficulty,
                                   dailyKey: dailyKey)
            if progress.settings.autoNotes {
                fresh.fillAutoNotes()
                fresh.markBaseline()
            }
            game = fresh
        }
    }
}

/// Resolves the saved game **once**, on entry.
///
/// Reading `progress.savedGame` directly in the navigation destination meant the
/// destination re-evaluated whenever the store changed — and winning clears the
/// save, so the live game was swapped out for `MissingSaveView` mid-celebration
/// and the win sheet never appeared. The game must outlive its own save.
struct ResumeGameView: View {
    let slot: GameSlot
    @Environment(ProgressStore.self) private var progress

    @State private var game: KakuroGame?
    @State private var resolved = false

    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()
            if let game {
                GameHostView(game: game, resumed: true)
            } else if resolved {
                MissingSaveView()
            }
        }
        .onAppear {
            guard !resolved else { return }
            if let snapshot = progress.savedGame(slot) {
                game = KakuroGame(snapshot: snapshot)
            }
            resolved = true
        }
    }
}

/// Owns the game instance for the screen's lifetime.
struct GameHostView: View {
    @State var game: KakuroGame
    /// Restored from a save: its slot already belongs to it, so it may be
    /// saved before the player's first move.
    var resumed = false

    var body: some View {
        GameView(game: game, resumed: resumed)
    }
}

/// Reached when the save was gone by the time the screen opened (finished on
/// another path, or cleared). It used to be a sentence with no way out but
/// the back button.
struct MissingSaveView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()
            VStack(spacing: 16) {
                Text("That game is finished. Start a new one from Home.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.inkSoft)
                    .multilineTextAlignment(.center)
                Button("Back to Home") { dismiss() }
                    .font(.headline)
                    .tint(Theme.indigo)
            }
            .padding()
        }
    }
}

#Preview {
    ContentView()
        .environment(ProgressStore())
        .environment(PuzzleCache())
        .environment(MasteryTracker())
        .environment(EntitlementStore(source: PreviewEntitlementSource(owned: true)))
        .environment(PaywallPresenter())
        .environment(TodayClock())
}
