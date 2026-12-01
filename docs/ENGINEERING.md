# Engineering notes

Working notes: architecture, invariants, and the things that have already gone wrong once.

## Project Overview

Just Kakuro is an iPhone/iPad puzzle game (iOS 18+) that teaches players how to play Kakuro, modeled on Zach Gage's *Good Sudoku*: an interactive rules tutorial, a technique curriculum, a context-aware hint engine that explains techniques (not just answers), per-technique practice drills with mastery tracking, and busywork reduction (auto-notes, tap-a-clue combinations, digit highlighting).

### Kakuro rules
White cells form horizontal/vertical runs. Each run's clue (diagonal-split clue cell: top-right = across, bottom-left = down) is the sum of its digits. Digits 1–9 only; no digit repeats within a run. Exactly one solution per puzzle.

### Technique curriculum (order = source of truth)
`Technique` enum: duplicateInRun → magicBlock → crossReference → minMaxBounds → nakedSingle → hiddenSingle → combinationReduction → surplusDeficit, then (1.3, advanced) innieOutie → regionPair → regionTotals → twoChoices. This order drives the solver loop, difficulty grading, hint escalation, tutorial sequence, and practice menu. See "Advanced techniques (1.3)" for why the last four never touch generation.

## Build & Test

```bash
# Build
xcodebuild -project Kakuro.xcodeproj -scheme Kakuro -destination 'platform=iOS Simulator,name=iPhone 16 Pro,OS=18.5' build

# Tests (Swift Testing framework, KakuroTests target hosted by the app)
xcodebuild test -project Kakuro.xcodeproj -scheme Kakuro -destination 'platform=iOS Simulator,name=iPhone 16 Pro,OS=18.5'

# iPad
xcodebuild test -project Kakuro.xcodeproj -scheme Kakuro -destination 'platform=iOS Simulator,name=iPad Pro 11-inch (M4),OS=18.5'
```

Always pin `OS=` in destinations — this machine has iOS 18.x and 26.x runtimes and an unpinned name matches multiple simulators.

Two known test-environment quirks:
- Simulator **cloning for parallel testing intermittently fails** ("Device was allocated but was stuck in creation state"), and killing `CoreSimulatorService` does not always clear it. Fall back to `-destination 'id=<udid>' -parallel-testing-enabled NO`.
- `ThemeIsolationTests.dynamicColorsResolveOffTheMainThread` **fails under serial (non-cloned) runs** and passes under cloned parallel runs — the `UIColor(Color)` round-trip loses its dynamic provider without a fresh host environment. This is pre-existing and unrelated to app code; verified by stashing all changes and re-running. Do not "fix" the Theme code because of it.

## Architecture

Single Xcode project, objectVersion 77 with `PBXFileSystemSynchronizedRootGroup` — **new Swift files under `Kakuro/` and `KakuroTests/` are picked up automatically; never edit project.pbxproj to add files.**

- `Kakuro/App/` — @main, ContentView, `Route` enum navigation
- `Kakuro/Engine/` — pure logic, **no SwiftUI imports, all `nonisolated` value types (Sendable)**. Models, `SumCombinations` (UInt16 digit-bitmask combination table), `LogicalSolver` (human-technique solver; `nextStep(puzzle:board:)` powers hints), `BacktrackingSolver` (`countSolutions(limit:2)` uniqueness proof only), `KakuroGenerator`, `Difficulty`
- `Kakuro/Game/` — `KakuroGame` (@Observable @MainActor; `init(size:difficulty:)` generates, `init(puzzle:)` injects for tests/tutorial) + game views
- `Kakuro/Teaching/` — `HintEngine` (nudge → technique → highlight → resolution escalation), tutorial script DSL + fixture puzzles, practice drills, `MasteryTracker`
- `Kakuro/Design/` — `Theme` (semantic colors), `Motion` (named spring tokens only — no inline animation values), `Haptics`
- `Kakuro/Persistence/` — `ProgressStore` (@Observable, UserDefaults + Codable, versioned keys `kakuro.*.v1`, `init(userDefaults:)` seam for tests)
- `Kakuro/Store/` — the one-time unlock. `FeatureGate` (all gating as pure `nonisolated` functions — no StoreKit, exhaustively tested), `EntitlementStore` (@Observable, StoreKit behind an `EntitlementSource` protocol seam), `PaywallPresenter` + `PaywallView` + `LockedFeatureView`

## Monetization

One non-consumable, `de.kaikunze.kakuro.full`, $4.99. No ads, no subscription. ASC IAP id `6796737529`.

**Free:** Learn lessons 1–3 (rules / No Repeats / Magic Blocks), small + medium boards, every difficulty on them, and the "something here is wrong" error hint.
**Paid:** lessons 4–9, all Practice drills, mastery *display*, the escalating `HintEngine` ladder, large boards, Stats.

- **All gating decisions live in `FeatureGate`**, not scattered through views. Add a gate there and call it; `EntitlementTests` asserts the free set exactly, so a drifted gate fails a test rather than shipping.
- **`Transaction.currentEntitlements` is authoritative; `kakuro.entitlement.v1` is a display hint** so the first frame after a cold launch doesn't show locks to somebody who paid. `EntitlementSource.isOwned` returns `Bool?` — **`nil` means "couldn't determine" and must never downgrade**, or offline players lose what they bought. Read the comment on `Key.unlocked` before changing any of this.
- The `Transaction.updates` listener starts in `EntitlementStore.init`, not a view's `.task` — it has to be live before any transaction completes.
- **Gate the mastery display, not `MasteryTracker` itself.** It keeps recording for free players; showing an empty progress path to someone who just paid would punish the purchase.
- **Withholding a hint must not call `mastery.recordHint`** — that would silently damage the player's progress path for a hint they never saw. `HintPolicy` defaults to `.full` so existing `HintEngineTests` call sites are untouched.
- Paywalled rows stay **tappable** (they present the paywall); only mastery-locked rows are `.disabled`. A dead row neither teaches nor sells.
- **Settings always has a buy button until everything is owned**, directly above Restore ("Unlock everything" here; per item in apps that sell several). The purchase must never sit only behind locked features: App Review rejected Shikaku visionOS 1.2 under 2.1(b) because the reviewer opened Settings, found only Restore and could not locate the in-app purchase (2026-11-14). The review notes also name an exact tap path to the purchase sheet for every platform.
- Simulator testing: `StoreKit/Kakuro.storekit`, wired via the **shared** scheme at `Kakuro.xcodeproj/xcshareddata/xcschemes/Kakuro.xcscheme` (`<StoreKitConfigurationFileReference>`). Keep the config outside `Kakuro/` — the synchronized root group would otherwise ship it inside the app bundle. Note the scheme's `<TestAction>` must not contain an empty `<TestPlans>` element; that makes xcodebuild report "not configured for the test action".

## Conventions

- Swift 6, `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor` project-wide; Engine types are explicitly `nonisolated` so generation runs off-main
- Model-View pattern, **no ViewModels**; `@Observable` (never ObservableObject/@Published); `@Environment` for services; view state as enums; `.task(id:)` for async effects
- `struct` over `class`; classes `final`; no force unwraps
- Invariants: every shipped puzzle must be 100% solvable by `LogicalSolver` (hint guarantee — enforced in `KakuroGenerator.generate`); candidate sets are `UInt16` bitmasks throughout the engine; the `BacktrackingSolver` hot path (`candidates(at:)`) must stay allocation-free (arrays/filter/reduce there cost ~7µs/node vs ~1µs)
- Difficulty band thresholds in `Difficulty.swift` are p33/p66 tertiles over generated candidates per size. Recalibrate whenever generation, density, or rater weights change

## Generation architecture notes (learned the hard way)

- Random Kakuro fills are ~never unique (0/50 on 7x7). Uniqueness comes from `mutate()`: find where two solutions differ, change that cell's digit toward low-combination sums, re-check. ~34% of small fills converge within 20 rounds
- Denser blocks + capped run lengths (4/5/5 per size) are what make medium/large generation viable — long runs are ambiguity factories
- `generate()` is bounded by a deterministic **node budget** (0.6M/3M/8M per size), not attempt counts; a wall-clock deadline would break per-seed determinism that `GenerationTests` asserts
- Band-match rate is governed by `maxCandidates(for:)` — how many off-band candidates to reject before settling for the nearest band. It was a flat 4 and gave ~55% match; per-size (24/12/10) gives 19–20/20 at every size and barely moves latency (small worst 0.14s, large worst ~6s)
- The fallback path (budget exhausted) ships **pre-verified solution grids**, three per size, not a template plus repair. Searching there is the wrong tool: a Kakuro fill is almost never unique, so the old template loop could churn ~14s on medium and still return an ambiguous board. `bakedFallbacksAreUniqueAndSolvable` re-proves the shipped grids
- Native -O timings: small ~0.03s, medium ~0.3s, large 1–2s (worst ~7s). Debug simulator is ~5x slower — perf-test budgets account for that
- Fast engine iteration without the simulator: compile the engine into a CLI binary —
  `swiftc -O -o bench Kakuro/Engine/*.swift "$(tools/puzzlekit-sources.sh)"/*.swift main.swift` (Engine has no UIKit/SwiftUI imports; keep it that way. Since 1.2 `DayKey` comes from PuzzleKit, so its sources go in the same module; `DailySeed.swift` imports it behind `#if canImport(PuzzleKit)`). Write benchmark output to stderr (stdout is block-buffered under a pipe)

## Actor isolation in `Kakuro/Design/`

The project sets `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`, so **every unannotated type is `@MainActor`** — including closures it hands to UIKit.

- `Theme` and `Motion` are **`nonisolated`**, and that is load-bearing. `UIColor.init(dynamicProvider:)` is imported without `NS_SWIFT_SENDABLE`, so a closure literal passed to it inherits MainActor isolation and Swift 6 emits an executor assertion in its prologue. UIKit resolves dynamic colors on `com.apple.SwiftUI.AsyncRenderer`, so that assertion trips and the app traps (`EXC_BREAKPOINT`). It shipped this way and crashed **intermittently, anywhere** — including idle on Home — because whether a given resolve lands off-main is a race.
- `Haptics` is `@MainActor` and must stay so (`UIFeedbackGenerator` is `NS_SWIFT_UI_ACTOR`; `enabled` is mutable global state).
- **Never hand a closure to an unannotated UIKit API from MainActor-isolated code.** Mark the type `nonisolated` *and* the closure `@Sendable`.
- Guarded three ways by `ThemeIsolationTests`: a compile-time guard (`nonisolated` helpers that fail the *build* if the annotation is lost), a runtime guard resolving every color off-main, and a source scan that fails if a dynamic provider appears outside `Theme.swift`.

## View identity: a screen must outlive the state that created it

`ContentView`'s `.resumeGame` destination used to read `progress.savedGame` inline. Once that became observable, winning — which clears the save — invalidated the destination and swapped the live game for `MissingSaveView` *mid-celebration*, so the win sheet never appeared. `ResumeGameView` now resolves the snapshot **once** on appear. Resolve navigation input into `@State` at entry; don't re-derive a screen's existence from mutable state it will itself mutate.

## Persistence invariants

- The saved game must be written **as the player works** (`GameView.persist()` on board change, scene backgrounding, and disappear). Saving only on `game.phase` change silently loses everything: a game that is started and never paused never changes phase
- `ProgressStore.savedGame` is observable state, not a UserDefaults read. A view body that calls `defaults.object(forKey:)` never invalidates, so the Continue card would not appear until the app was relaunched
- Covered by `savedGameIsVisibleImmediatelyAndAfterRelaunch`; both halves regressed independently

## End-to-end verification in the simulator

Unit tests cannot reach view lifecycle (save triggers, layout, contrast), and both persistence bugs above survived a green suite. To drive the app:

```bash
python3 -m venv venv && venv/bin/pip install fb-idb   # idb_companion is already on this machine
venv/bin/idb connect <udid>
venv/bin/idb ui describe-all --udid <udid>            # accessibility tree = element coordinates + VoiceOver check
venv/bin/idb ui tap --udid <udid> <x> <y>             # coordinates are POINTS, not pixels
```

**Drive from a single Python process, not a shell loop.** Chained `idb ui tap` calls in one Bash invocation drop taps; the same taps issued via `subprocess` from one Python script land reliably (16 in a row, verified). An earlier note here claimed "only the first tap per shell invocation registers" and blamed idb — that was mostly the Theme isolation crash killing the app mid-sequence. Both effects exist; the Python driver avoids both.

**Confirm every tap from the tree, and check liveness separately.** A dropped tap and a dead app look identical from the outside. After each tap re-read `describe-all` and assert the label changed; check `xcrun simctl spawn <udid> launchctl list | grep -i kakuro` for liveness, and diff `~/Library/Logs/DiagnosticReports/` (note: reports get rotated into `Retired/`) for new `.ips` files.

**`KakuroGame.tap()` toggles selection.** Tapping an already-selected cell *deselects* it, so the next digit press is a no-op. A driver that re-taps a cell it already selected will look like the app is ignoring input.

**Getting a puzzle's solution:** read the app's own save — `xcrun simctl get_app_container <udid> de.kaikunze.kakuro data` → `Library/Preferences/de.kaikunze.kakuro.plist` → `plistlib` → `json.loads(pl["kakuro.saveGame.v1"])` → `generated.puzzle.cells[r][c].white.solution`. The save only exists after a board change or a backgrounding, and `[GridPosition: Int]` encodes as a **flat alternating array**, not an object. Read while booted (cfprefsd serves the live value); only *write* with the sim shut down.

## Tutorial lessons: bake the early curriculum

`TutorialPuzzles.bakedTechniques` is the source of truth for which lessons have a hand-authored board and script; `TutorialFixtureTests` iterates it, so the list cannot drift.

Lesson 2 (`duplicateInRun`) used to fall through to `generatedLesson` → `PracticeDrills.drillPuzzle`, which runs **up to 25 serial `KakuroGenerator.generate` calls** — measured at **0.66s native -O**, so ~3.3s in a debug simulator and worse on older hardware. It also *never succeeded*: all 24 seeded attempts failed the `duplicateInRun >= 2` filter and it returned the easy fallback, a 12-cell board with a `duplicateInRun` count of **zero**. The lesson teaching No Repeats shipped a board that never needs No Repeats. `earlyLessonsAreBakedNotGenerated` guards the class of regression; `bakedLessonsLoadPromptly` is the loose timing backstop.

Two things to know when authoring a lesson board:

- **`duplicateInRun` does not appear in a from-empty `LogicalSolver` trace.** Its detector needs a digit already placed, and `magicBlock`/`crossReference` reach the same cells first. Judge a No-Repeats board by the trace *after* the scripted entries (`noRepeatExamStaysInsideTheCurriculum` does), not by `techniqueProfile`.
- Verify uniqueness with the engine before writing any copy around a board — `swiftc -O -o bench Kakuro/Engine/*.swift main.swift`, then `BacktrackingSolver.countSolutions(puzzle, limit: 2).count == 1`. Small boards are very often ambiguous.

Lessons 4–9 still generate. They are all paid, so **the first thing a paying customer opens is the slowest screen in the app** — worth baking next, or at minimum routing through `PuzzleCache` with real progress instead of an indefinite spinner.

`TutorialEngine.advance()` clears `notesMode` when entering `.solveFreely`. Without it, a preceding `.requireNote` step left notes mode on, every digit the player entered in the exam became a note, and the board could never reach `.won` — Cross Reference was uncompletable. `tutorialEngineWalksBakedLesson` covers every baked lesson now; the old test only ever walked the rules lesson, which has no `.solveFreely` step.

## Puzzle delivery: warm one key, await it, never race it

`PuzzleCache` stores **tasks, not finished puzzles** (`entries: [CacheKey: Entry]`, each holding a `Task<GeneratedPuzzle?, Never>`). That is the whole design: a claim on a key that is already generating *awaits that task*. The previous split of `cache` + `inFlight` let `takePuzzle` miss the cache and start a **second** generation while the first ran, so the player waited on the one that started later and the first board was discarded. With one table the race cannot be expressed.

- `warm(size:difficulty:)` — speculative, `.utility`, cancels any **other running unclaimed** entry. At most one speculative generation at a time: nine concurrent ones (the old picker-mash behaviour) starve the cooperative pool and slow the board the player is actually waiting for.
- `request(size:difficulty:) -> PuzzleRequest` — claims the key, returning the progress stream **and** the handle in one synchronous call. Splitting them puts a suspension point where progress is missed or the entry is rebuilt underneath.
- **A cancelled entry must be removed from the table.** It resolves to `nil` forever, so leaving it makes every later request for that key hang. Not an optimization — `cancellingDropsTheEntrySoALaterRequestStartsFresh` pins it.
- **Identity-guard every `entries[key]` write** (`entries[key] === entry`); that is why `Entry` is a `final class`. A late-finishing task must not clobber a fresher entry.
- Cancellation reaches the generator via `withTaskCancellationHandler` in `PuzzleRequest.puzzle()`. Bind the `Task` to a local first — `onCancel` is `@Sendable` and may run off-main, so it cannot capture the MainActor-isolated `Entry`.
- `init(generate:)` is the test seam. `PuzzleCacheTests` had to be written from scratch; the absence of any test here is how the double-generation bug shipped.

Warming policy lives in `HomeView`, not `ContentView`: it warms the key the pickers point at, restored from `ProgressStore.lastPlayed`. **`isRestoring` is load-bearing** — assigning `newGameSize` fires the size gate, and at launch `entitlements.isUnlocked` can still be false, so restoring a large board would show a paying customer a paywall on cold launch.

### Generation cost, measured (native -O; debug simulator ≈5×)

| | easy | medium | hard |
|---|---|---|---|
| medium | p50 0.16s, p95 1.79s | p50 0.19s, p95 0.84s | p50 0.44s, p95 1.51s |
| large | **p50 2.38s, max 7.00s** | p50 0.97s, max 3.78s | p50 0.28s, max 1.66s |

**Hard is not slower than medium** — `fill`'s digit ordering only special-cases `.easy`, so `.medium` and `.hard` take byte-identical search paths. **Easy is the expensive band**, and `large/easy` is the worst case in the app. The `.easy` extreme-digit bias is why: removing it makes large/easy ~2× faster with no band-accuracy loss, but makes *medium* slower. It is size-dependent; do not touch it without a calibration run.

## The Daily (1.1): seed, schedule and RNG order are shipped API

Ported from Hashi (`Engine/DailySeed.swift`). Every player gets the same board for a local calendar day.

- Seed: FNV-1a over `"kakuro.daily.v1.YYYY-MM-DD"`. The prefix differs from Hashi's on purpose. Weekday comes from Zeller, never `Calendar`, so a time zone cannot shift the schedule.
- Schedule: Mon/Tue small/easy, Wed/Thu medium/medium, Fri medium/hard, **Sat and Sun large/hard**. Hashi's Saturday is large/medium; here that measured p90 3.6 s native -O over 18 dailies and missed its band 3 times, while large/hard was p90 1.8 s. large/easy is never scheduled.
- **Never change the seed string, the schedule, or the order of RNG draws in the generator** once 1.1 ships: each rewrites every player's past and future dailies. `DailySeedTests.goldenBoardForNewYear2026` pins a whole board, so any of the three moving fails a test. Do not update that expectation; fix the regression.
- `PuzzleCache.CacheKey` is `.standard(size, difficulty)` or `.daily(DayKey)`. A consumed daily is **not** re-warmed: the next request would rebuild the same board, and warming it would cancel the standard key Home keeps hot.
- The day travels in `KakuroGame.dailyKey` and the optional `Snapshot.dailyKey`, so a resumed daily still counts. 1.0 saves decode with `dailyKey == nil` (`saveFromBeforeDailiesStillDecodes`). Home's Daily card resumes the saved game when it is today's daily, rather than starting the board over.
- Streak (`ProgressStore.daily`, key `kakuro.daily.v1`): `displayStreak(today:)` is computed, so a missed day shows 0 with nothing running at midnight. **Finishing an older daily late records its time and leaves the streak alone.** Hashi resets the counter to 1 in that case, which breaks a live streak (`finishingAnOlderDailyLateKeepsTheStreak`).
- Gate: the Daily is free at every size (`FeatureGate.isDailyAvailable`), weekend large boards included; `shouldOfferUnlock` adds a line to the win sheet after a free weekend daily. Stats is no longer locked as a whole: the Daily panel is free, and the rest is locked inline.
- Dailies also count toward best times and solve stats, as in Hashi.

## PuzzleKit and the 1.2 save model

1.2 is the first game on PuzzleKit, the family's shared package
(github.com/justpuzzles/PuzzleKit; its README lists what is in v0). It is
linked through an `XCRemoteSwiftPackageReference` pinned to a revision
(`Package.resolved`), the one project edit a synchronized root group can't
make for you, and re-exported once in
`App/PuzzleKitExports.swift`, so app files and `@testable import Kakuro` tests
see `DayKey`, `DailyRecord`, `SaveSlots`, `TodayClock` and `DailyShare` without
importing anything. A plain clone builds; Xcode fetches the kit. To change
the kit and a game together, drag a local `../PuzzleKit` into the project
(a local package overrides the remote one) and set `PUZZLEKIT=../PuzzleKit`
for the bench, then push the kit and bump the pinned revision.

- **Two save slots.** `GameSlot.standard` keeps the 1.1 key
  `kakuro.saveGame.v1` (a downgrade still finds the game); `.daily` is
  `kakuro.saveGame.daily.v1`. A snapshot picks its slot from its own
  `dailyKey`, so a daily cannot land in the standard slot. On launch, a 1.1
  daily found in the old single slot is moved to the daily slot.
- **A board with no moves is never saved** (`GameView.persist`,
  `hasProgress: resumed || game.hasMoves`). A resumed game owns its slot, so it
  saves even before its first move; otherwise undoing everything would leave
  the slot one move behind. Play asks before starting over a saved standard
  game, because the new board takes the slot at its first move.
- **`ProgressStore.recordWin` is the only win path.** It records the daily
  first, and a `.replay` outcome skips stats and best times. Before 1.2 a
  replayed daily counted as a second solve and could set a "best" on a board
  already seen. A late first solve of an older daily still counts.
- **`TodayClock` is the only source of today.** Home, Stats and the win sheet
  read `clock.today`; `KakuroApp` refreshes it when the scene becomes active,
  and PuzzleKit refreshes it on `NSCalendarDayChanged` and the time-zone and
  clock notifications. `DayKey(date: .now)` in a view body is the 1.1 bug
  (Home stale after midnight); don't reintroduce it.
- **Only the newest `EntitlementStore.refresh` started may write.** The
  launch refresh, the update listener, purchase and restore all overlap; a
  slow `false` landing after an Ask to Buy approval relocked a paying player.
  An older answer is dropped even when the newer one was `nil`, because it may
  have started before the purchase; dropping only keeps the cached value, so
  it never downgrades. A verified `.purchased` unlocks at once.
- **Auto notes are the baseline.** `KakuroGame.markBaseline()` runs after the
  loader fills Auto notes, and `hasMoves` compares against it. Once a game has
  saved, it keeps saving (`GameView.ownsSlot`). A replayed, already-solved
  daily takes no slot.

## Uniqueness is a runtime guarantee, not a convention

`generate` has exactly one exit, and everything passes `verified(_:size:)`: `countSolutions(limit: 2, nodeLimit: 200_000)` requiring `!aborted && count == 1`, then `LogicalSolver.solve` requiring `.solved`. Measured cost **17ms p50 / 84ms max on large — 0.7% of a 2.4s generation**.

Before this, the budget-exhausted fallback returned a baked grid with **no uniqueness check at all**, and passed `logical.solved` to the rater instead of requiring it — an unsolvable grid would have shipped as a high-scoring "hard" puzzle the hint engine could not teach. `verifiedFallback` now returns the first baked grid that passes.

`search(_:control:rng:)` is the old loop moved **verbatim**. **Never reorder or add an RNG draw there** — band-match rates and the calibrated `DifficultyRater.thresholds` are a pure function of the seeded stream. The check that this held: band-miss counts per (size, difficulty) were identical before and after the extraction.

`KakuroGenerator.Control` carries `isCancelled` and `onProgress`. The probe is explicit rather than a `Task.isCancelled` read inside the Engine, so generation stays independent of task context; callers pass `{ Task.isCancelled }`, which is *evaluated* on the generating task. Probes sit at cold sites only — the outer loop, the repair loop, and `fill`'s recursion gated at `steps & 0x3FF`. **Never probe inside `BacktrackingSolver.candidates(at:)`**; that path is pinned allocation-free at ~1µs/node.

## Three techniques never appear in a solve trace

Measured across 108 generated boards spanning every size and difficulty:
`duplicateInRun`, `hiddenSingle` and `surplusDeficit` appear in **zero** of them
(`combinationReduction` appears in only 16). The detectors ahead of them in
curriculum order always reach the same cells first — a placement already strips
the digit from its run-mates' candidates, so the dedicated no-repeat step never
has work, and the cheap eliminations finish the board before the arithmetic ones
are consulted.

Consequences, all of which bit at once:

- Their Practice drills cannot be found by search. `drillPuzzle` used to run 25
  generations and then hand back a board with **zero** uses of the technique it
  advertised. Those three now use hand-authored boards (`PracticeDrills.bakedGrids`);
  `PracticeDrills.handAuthored` is the source of truth and the tests iterate it.
- `MasteryTracker.recordEntry` credits the hardest technique in the deduction
  chain, so these three can never be credited through play either. Their only
  route to `.learned` is `recordDrillCompleted`, which is why the baked drills
  matter beyond load time.
- `TechniqueRecapView` will never list them on a win sheet.

`PracticeDrillTests.handAuthoredTechniquesAreUnsearchable` pins the premise: if
it starts failing, detector precedence changed and these could go back to being
searched. Everything else uses `Options.accepts`, a predicate checked against the
solve histogram inside the search, which replaced 24 generate-and-discard rounds
with one filtered search (measured 0.004–0.115s, from up to 1.23s).

## Advanced techniques (1.3): never in generation

Innies & Outies, Pair Arithmetic, Region Totals and Two Choices live in
`Engine/AdvancedTechniques.swift`, appended to `Technique` (raw values 8-11:
mastery records persist raw values, so never insert before them).

- **`SolverDepth` keeps them out of generation.** `LogicalSolver.solve` defaults
  to `.core`, and every generator call site uses it, so generated boards, the
  dailies, `DifficultyRater` scores and the golden board are byte-identical to
  1.2. Had they joined the core loop, boards the core used to reject would
  start passing `logical.solved`, and the seeded stream would ship different
  boards for every past and future daily. `generatedBoardsNeverUseAdvancedTechniques`
  and `advancedDepthMatchesCoreOnGeneratedBoards` pin this.
- **Hints use `.advanced`** (`nextStep(puzzle:board:)` defaults to it), but the
  advanced detectors run only after all eight core ones return nil. On a
  generated board that never happens, since those are core-solvable by
  construction. So the advanced techniques reach players through the four
  baked lessons and twelve baked drills, and through hints on those boards.
  An "Expert" difficulty that *requires* them is the next step, and it is a
  generation change: new band, new calibration, never on the daily schedule.
- **Every detector is sound against the candidates it is given.** Regions are
  connected groups of up to three same-direction runs (`maxRegionRuns`);
  sum(crossing clues) − sum(region clues) = sum(outies) − sum(innies). One open
  cell is Innies & Outies, two is Pair Arithmetic (cells sharing a run must
  differ), three or four is Region Totals (exact enumeration). Two Choices
  assumes one digit of a two-candidate cell, follows at most
  `maxChainLength` (8) core steps, and needs a broken run (repeat, wrong full
  total, empty cell, no combination left); it takes the shortest chain on the board.
  `advancedStepsAreSound` checks every shipped advanced board; the bench below
  found no unsound step over ~380 stalled boards.
- **Coverage, measured** (bare-swiftc bench over seeded random fills repaired
  to uniqueness): 11% of unique small boards (337 of 3070) and 25% of medium
  (47 of 187) stall the core. The four techniques finish 95% and 91% of
  those. First advanced step on small: Pair Arithmetic 170, Innies & Outies 102,
  Region Totals 45, Two Choices 11.
- **Lesson and drill boards came from a search, not by hand.** Lessons: tiny
  random shapes (3x4 to 4x5 interiors) filtered for unique, core-stalled and
  exactly one advanced technique. Drills: the three smallest bench boards
  (12-14 cells) per technique. Each lesson starts from
  `TutorialPuzzles.basicsStall`, the core's fixpoint shown as notes, so the copy
  can say "your notes show 2 or 4". The `...LessonFacts` tests pin every number
  the copy quotes; change a board and they fail before the copy lies.
- **Mastery:** `unlockEarnedSuccessors` runs on load, so a 1.2 player who
  finished Sum Arithmetic finds Innies & Outies open. A 1.3 save read by 1.2
  would fail to decode its mastery dictionary (unknown raw values) and fall
  back to the fresh state; a downgrade costs mastery progress, nothing else.
- **Gating is unchanged:** lessons past Magic Blocks and all drills are in the
  unlock, so the advanced four are paid. The paywall pitch says "ten more lessons".

## iPhone Duo layouts (1.3, branch `duo`)

The play screen is laid out by `GameLayout` (`Game/GameLayout.swift`) from the
window's **shape**, its **width class** and the Duo's **fold**: never from the
device, the idiom or `UIInterfaceOrientation`. The table in that file is the
spec. In short:

- Compact (iPhone, Duo outer display): unchanged, combinations stay a sheet.
- Tall regular (iPad portrait, Duo inner portrait): `CombinationPanel(.strip)`
  above the pad, which has 54pt keys.
- Wide regular (iPad landscape, Mac, Duo inner landscape): board leading, a
  side column with status, `CombinationPanel(.card)`, `SessionCard` and the
  3×3 keypad with 62pt keys (`NumberPadView(arrangement: .keypad)`).
- An active fold (`ActiveFold.read`, `GeometryProxy.reservedRegions(kind:
  .division)` on iOS 27.1) splits the stack at the fold: tabletop puts the
  board above it and everything else below, book puts the board leading
  and the column trailing. The stack's spacing **is** the fold's band, so
  the board can never straddle it. A flat Duo's fold is inactive and zero
  wide, so nothing changes while the device is flat.

Traps:

- **The combinations used to cover the board everywhere.** The sheet carried
  `.presentationCompactAdaptation(.popover)` but was presented with `.sheet`,
  which made it a sheet even on iPad. A regular-width window now shows the
  panel inline and never presents the sheet.
- **State that a fold must keep lives in the model.** Opening or closing the
  Duo swaps compact and regular width mid-game. The pinned clue
  (`KakuroGame.combinationClue`) drives both the sheet (compact) and the
  panel (regular), so it moves between them instead of being dropped. The
  sheet's binding only writes nil back while compact.
- **One view tree for every shape.** `legacyLayout` switches an `AnyLayout`
  between `HStackLayout` and `VStackLayout` rather than branching into two
  stacks. Branches gave the board a new identity on every fold, which replayed
  its entrance animation.
- **The side column is short.** On a 669pt-high window, two runs of
  combinations plus the 62pt keypad leave no room for the session card, so a
  `ViewThatFits` drops it before the combinations. The card itself scrolls
  once a run's sets (20 in 4 has twelve) outgrow the column.
- **No `ArrangementView`.** Its split ratio is not documented closely enough
  to keep the board a whole number of cells and the column at a fixed width.
  `reservedRegions` gives the same result with layouts that stay identical to
  iOS 18 while flat.
- **Simctl alone cannot open or fold a Duo.** The device boots closed and
  only the outer display draws; the inner framebuffer stays black, and
  `simctl io screenConfig` power and geometry don't change that.
  `studio/duo/tools/duo-pose.sh <udid> close|portrait|landscape|tabletop|book`
  does it (SpringBoard's display tool service through `simctl spawn`), and
  its tabletop and book poses report a real active `.division` region, so the
  folded layouts were checked for real. Screenshots: `simctl io <udid>
  screenshot --display=LCD-1` (inner) or `--display=LCD` (outer);
  `studio/duo/tools/duo_capture.py` does a clean install per shot. Opened
  flat, a portrait-only iPhone app gets a real 951×669 landscape window, so
  the wide layout is not hypothetical. DEBUG builds also take `-KakuroWindow
  669x951` (lays the app out in a window that size, scaled to fit, for an
  iPad simulator) and `-KakuroDebugFold` (a fake 34pt fold across the
  window's middle). `-KakuroScreenshotScene game` opens a medium board
  part-solved with a run selected. All three are compiled out of Release.
- **The side column keeps its own width while flat.** Given a flexible outer
  frame too, it took half of the 951pt landscape window and the board shrank
  to 400pt. Only across a book fold does it fill the trailing half.

## The privacy manifest key is NSPrivacyAccessedAPITypeReasons

`Kakuro/PrivacyInfo.xcprivacy` declares one required-reason API: `UserDefaults`
under reason `CA92.1`, meaning the app reads and writes only its own defaults and
nothing leaves the device. `ProgressStore` keeps settings, stats, best times,
mastery and the saved game; `EntitlementStore` caches the purchase flag so a
paying customer does not see locks on the first frame after launch.

Builds 2 and 3 were both rejected with **ITMS-91056** because the reasons array
was keyed `NSPrivacyAccessedAPIReasons`. Apple's key is
`NSPrivacyAccessedAPITypeReasons`. One missing word, and the manifest is invalid.

Nothing in the local toolchain finds this. The file is valid property list, so
`plutil -lint` passes and `altool --validate-app` passes, and the build even
processes to `VALID` in App Store Connect. Apple's privacy-manifest validator
runs after processing and reports by email only, which means the round trip is
roughly an hour per attempt.

`privacyManifestUsesApplesKeyNames` in `KakuroTests/ReleaseBuildTests.swift` is
the substitute. It checks the manifest against key names written out by hand from
Apple's documentation. Build 2's diagnosis went wrong by building its allowlist
from the manifest itself, which compared the misspelling against a copy of the
misspelling and called it valid, so the sets in that test stay hardcoded.

## The first in-app purchase must ride along with a version submission

Just Kakuro's visionOS 1.0 was rejected under **Guideline 2.1(b)** with "one or
more of the In-App Purchase products have not been submitted for review". The
IAP was complete: price, localization, promotional image, and an App Review
screenshot already `COMPLETE`. Its state was `READY_TO_SUBMIT`, which means
configured but never attached to anything.

An in-app purchase is not reviewed because it exists. It is reviewed because it
is an *item in a review submission*, alongside the app version. Every one of the
four platform submissions contained exactly one item, the app version, so the
IAP was invisible to review.

Two things about the API cost real time and are worth writing down:

`POST /v1/inAppPurchaseSubmissions` looks like the answer and is not, for a
first submission. It returns "InAppPurchase X has no pending version for
submission" even when the IAP has a version sitting in `READY_FOR_REVIEW`. That
endpoint is for an IAP being updated on an app that is already approved.

The relationship on `reviewSubmissionItems` is **`inAppPurchaseVersion`**,
pointing at an `inAppPurchaseVersions` id, not `inAppPurchaseV2` and not the IAP
id. `inAppPurchaseVersion` does not appear in the list of valid `include`
parameters, so it cannot be discovered by probing `include`; it only shows up
when a POST is attempted.

The recovery, once a submission has been rejected, is short: cancel it with
`PATCH {canceled: true}`. App Store Connect then creates a replacement
submission **already containing the IAP version**, which is why trying to add
the IAP again returns `RELATIONSHIP.INVALID.NOT_ALLOWED`. Add the app version to
that new submission and submit it.

An IAP is approved once for the whole app, not per platform, so a single
submission carrying it is enough to satisfy the other platforms queued behind
it.

## Statistics invariants

- **Background = paused.** `GameView` pauses on `scenePhase` leaving `.active`.
  `tick` adds a wall-clock delta and `Task.sleep` is on a continuous clock, so
  without this an overnight background folded ~8 hours into `elapsed`, inflating
  lifetime play time and poisoning first best times.
- **Solves are filed under the *requested* difficulty**, via
  `KakuroGame.difficultyForRecords`. `generate` returns the nearest band when its
  budget runs out, and everything else (`PuzzleCache`, `Route`, `recordLastPlayed`)
  keys on the request; stats used to key on the delivered band, so a best time
  could land in a column the player never chose. `Snapshot.requestedDifficulty`
  is optional so older saves still decode.
- **Only the player earns mastery.** `recordEntry` takes `unaided:` because it
  cannot infer it: a digit placed by tapping Apply on a hint looks identical from
  the board state. `KakuroGame.claimMasteryCredit(at:)` makes each cell pay out
  once per game, so place/undo/replace cannot farm credit.
- Time formatting lives in `TimeFormatting`, not in three private view copies.
  The copies are why a 72-minute solve rendered "72:14" and a first solve under a
  minute rendered "0m played".

## Driving the app: two traps that fake a pass

- The segmented size/difficulty pickers expose **no accessibility segments** —
  they are bare `TabGroup`s. A label-based tap silently does nothing, and the
  test then measures the *default* selection while appearing to pass. Tap them by
  coordinate (size row y≈280, difficulty y≈325, segment centres at x≈92/201/310
  for a 402pt-wide screen) and confirm by screenshot or white-cell count.
- `KakuroGame.tap()` toggles selection and the app auto-advances it, so a blind
  tap-cell-then-digit loop deselects and drops entries. Read the entries back
  from the tree (`row R, column C, <digit|empty>`) and retry until they match.
- The saved game reaches the plist through cfprefsd, which buffers. Poll for
  `kakuro.saveGame.v1` rather than reading once.

## Hardware keys on iOS: a first responder, not SwiftUI focus

1.2 routed keys through `.focusable()` + `@FocusState` + `onKeyPress` on every platform. On an iPad with a keyboard attached (App Store build) no key did anything. The failure never reproduced in a simulator, Debug or Release, iPadOS 18.5, 26.5 or 27.0, through every flow tried. That is the trap: `onKeyPress` hears keys only while its view holds focus, focus was asked for once in `onAppear`, and a request that is not granted fails silently and is never repeated.

- **iOS takes keys through `KeyCatcher`** (`Game/KeyboardInput.swift`): a zero-size `UIView` that is first responder and reads `pressesBegan`. It re-claims first responder on every SwiftUI update, on scene activation, when the window becomes key and on `GCKeyboardDidConnect`. It stands down while a sheet is presented.
- **The Mac takes keys through `MacKeyMonitor`**: an `NSEvent` local monitor scoped to the board's window, quiet while a sheet is attached or a text field has focus (Numeriqo's pattern; Numeriqo measured `onKeyPress` dropping every key on the Mac). Only visionOS keeps `onKeyPress`; tvOS has neither.
- **Digits map by key position** (`UIKeyboardHIDUsage`), so AZERTY's number row and the number pad work. Z (undo) and N (notes) map by character, because letters move with the layout. Keys with no usable key code fall back to the character.
- **`pressesBegan` does not repeat.** Held arrows repeat on the catcher's own timer; nothing else repeats (a held digit would enter and clear in turn).
- **The simulator proves the wiring, not the device.** `KeyboardUITests` types into a running board, and `idb ui key <HID usage>` sends real key events (30–38 digits, 41 Esc, 42 Backspace, 79–82 arrows). XCUITest on iOS does not deliver Escape or Backspace at all. A keyboard change still needs one pass on a real iPad before it ships.

## The digit highlight belongs to "nothing selected"

Tapping a pad digit with no square selected lights it and dims the squares it cannot go in. Through 1.2 only the same tap could switch it off, and with a square selected the pad enters digits, so the key stayed lit while it was being typed with. The rule now lives in `KakuroGame`: `highlightedDigit` is `private(set)`, set by `toggleHighlight` only while nothing is selected, and cleared by `selected`'s `didSet` and by a win. Squares that hold the digit are not dimmed. A digit key with nothing selected does what the pad does; Escape clears the selection first, then the highlight.

## Calibration workflow

1. Build a CLI bench (above) that loops `makeTopology` → `fill` → mutate-repair → `LogicalSolver.solve`, collecting `DifficultyRater.score` for 30+ unique+solvable candidates per size
2. Paste p33/p66 into `DifficultyRater.thresholds`
3. Re-run `GenerationTests` (band-match assertions are intentionally loose — 60% — since `generate` returns nearest-band on budget exhaustion)

## Project Configuration

- App Store name: **Just Kakuro** · Bundle ID: `de.kaikunze.kakuro` · Team: `8H42EZRCCP` · App Store Connect app id `6796701026`, SKU `7778`
  The ASC record began life as "MathMaze" on `de.kaikunze.mathmaze`; on 2026-07-31 it was renamed and repointed to `de.kaikunze.kakuro` (registered bundle id `C7X5B3UVJ4`). That was only possible because no build had been uploaded yet — **once the first build lands, the bundle ID is locked forever.** The Xcode target is still named `Kakuro`, so the product is `Kakuro.app` with display name "Just Kakuro"
- iOS 18.0+, iPhone + iPad (`TARGETED_DEVICE_FAMILY = 1,2`), portrait on iPhone, all orientations on iPad

