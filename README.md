# Just Kakuro

An iPhone and iPad app that teaches you to play Kakuro, then gets out of the way.

Kakuro is a crossword with sums instead of words. Every run of white cells adds
up to its clue, and no digit repeats inside a run. That is the whole rulebook.
Getting good at it is another matter, which is what this app is for.

Website and privacy policy: <https://kaikunze.de/justkakuro/>

## What is in here

Swift 6 and SwiftUI, iOS 18 and later. No third-party dependencies.

| Path | What it holds |
|---|---|
| `Kakuro/Engine/` | Pure logic. Generator, backtracking solver, human-technique solver, difficulty rating. No SwiftUI, all `nonisolated` value types. |
| `Kakuro/Game/` | The play screen, board rendering, number pad, puzzle cache. |
| `Kakuro/Teaching/` | Lessons, the hint engine, practice drills, mastery tracking. |
| `Kakuro/Store/` | The one-time unlock. StoreKit 2 behind a protocol seam. |
| `Kakuro/Persistence/` | Settings, stats, best times and the saved game. |
| `KakuroTests/` | 202 unit tests (`KakuroUITests/` holds the UI tests and accessibility audits). |
| `docs/ENGINEERING.md` | Architecture, invariants, and the mistakes already made once. |

## Two things worth knowing about the engine

**Every shipped puzzle is proved unique before you see it.** `generate` has a
single exit, and everything leaving it passes a check that the board has exactly
one solution and can be finished by the curriculum's own techniques. A board
that fails either test is never returned. Random Kakuro fills are almost never
unique, so uniqueness comes from a repair loop that finds where two solutions
differ and mutates that cell toward tighter sums.

**Four advanced techniques sit outside generation on purpose.** Innies &
Outies, Pair Arithmetic, Region Totals and Two Choices (1.3) run only after the
eight core techniques stall, and the generator never asks for them, so they
cannot change a generated board or a Daily. Their lesson and drill boards came
from a bench search for unique boards the core can't finish and exactly one
advanced technique opens. `docs/ENGINEERING.md` has the measurements.

**Three of the eight core techniques never appear in a solver trace.** No Repeats,
Only Place and Sum Arithmetic are always reached first by a cheaper detector, so
searching for a board that exercises them cannot succeed at any size or
difficulty. Their practice drills use hand-authored boards instead. There is a
test that pins the premise, so if detector precedence ever changes, it fails and
says so.

## Building

Kakuro uses [PuzzleKit](https://github.com/justpuzzles/PuzzleKit), the shared
puzzle package, as a Swift package pinned to a revision; Xcode fetches it, so a
plain clone builds:

```
git clone https://github.com/justpuzzles/justkakuro.git kakuro
cd kakuro
```

```
xcodebuild -project Kakuro.xcodeproj -scheme Kakuro \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro,OS=18.5' build

xcodebuild test -project Kakuro.xcodeproj -scheme Kakuro \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro,OS=18.5'
```

Pin `OS=` in the destination. An unpinned device name can match several
simulator runtimes.

## Licence

Copyright Kai Kunze. All rights reserved.
