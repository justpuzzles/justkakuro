# Next release: move the web addresses

On 2026-11-10 the code moved to **github.com/justpuzzles/justkakuro**. The old
repo **kkai/justkakuro** stays, only to serve the pages the live app and its App
Store listing point at. Don't delete it: that would take
kaikunze.de/justkakuro/ offline.

In the next release, once the app's page exists at justpuzzles.app/kakuro/
(see "Websites" in the workspace README):

- [ ] ASC version: Support URL and Marketing URL
      kaikunze.de/justkakuro/ → https://justpuzzles.app/kakuro/
- [ ] ASC App Information: Privacy Policy URL
      kaikunze.de/justkakuro/justkakuro-privacy.html → https://justpuzzles.app/kakuro/privacy/
- [ ] In-app links (Settings / About) that still say kaikunze.de/justkakuro/
- [ ] After that release is live: turn kkai/justkakuro's gh-pages into
      redirects to the new pages (old binaries keep their links), then
      archive kkai/justkakuro.

Local clones have two remotes: `origin` (justpuzzles, code) and `kaikunze`
(kkai, the old pages). Push code to `origin` only.

## Before uploading: keyboard on a real iPad

Branch `fix/ipad-keyboard-highlight` replaces the iOS key path (see
"Hardware keys on iOS" in docs/ENGINEERING.md). The 1.2 failure never showed
in a simulator, so the simulator cannot sign this off.

- [ ] iPad with the keyboard attached before launch: arrows move, digits
      enter, 0 and Backspace erase, N toggles notes, ⌘Z undoes, Esc deselects
- [ ] Attach the keyboard with a board already open: same keys work
- [ ] After the ⋯ menu, a hint, Pause (Space resumes) and switching apps
- [ ] Pad highlight: light a digit with nothing selected, select a square,
      the key goes dark

# 1.3: iPhone Duo (branch `duo`)

What's New line drafts (one of these, alongside the advanced lessons):

- "Made for iPhone Duo: open it up and the board gets bigger, with the
  combinations for your square right underneath. Fold it and the board moves
  to the top half."
- Short: "iPhone Duo and iPad: combinations now show beside the board instead
  of covering it."

Screenshots in `AppStore/screenshots/duo-upload/`, numbered in display order:

- [x] `01-inner-light-game.png` inner portrait (2007×2853): a medium board half
      solved, a run selected, the combinations strip.
- [x] `02-inner-light-game-landscape.png` inner landscape (2853×2007): the side
      column with the combinations card and the 3×3 pad.
- [x] `03-outer-light-game.png` outer (1398×2034).
- [x] `04-inner-dark-game.png`, `05-outer-dark-game.png`: the same in dark.

`DUO_UDID=<udid> python3 AppStore/capture_duo.py` (on `studio/duo/tools/duo_capture.py`,
`-KakuroScreenshotScene game -KakuroScreenshotUnlock`). Boards are random: the 01 and 04
boards were picked from a few takes. Not uploaded; upload with
`studio/appstoreconnect/tools/duo_record.py kakuro` once 1.3 exists in ASC
(see `studio/appstoreconnect/screenshots/DUO-MANIFEST.md`).
