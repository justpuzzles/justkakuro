# Just Kakuro 1.3 (11): STAGED 2026-12-01, not submitted

Branch `release-1.3` (local, not pushed): advanced lessons, the iPad/Mac keyboard fix
(`fix/ipad-keyboard-highlight`), the iPhone Duo layouts (`duo`), the review prompt after the
fifth win, and Innies & Outies as the one free advanced lesson (Kai, 2026-12-01). 228/228 unit
tests on the iPhone 16 Pro 18.5 sim; builds for Mac, tvOS and visionOS. Archived with
`build/archive-1.3-11.sh` (ignored), validated and uploaded with altool.

| Platform | Version | Build 11 | Draft submission (gate passed) |
|---|---|---|---|
| iOS | `9a9c7098-4339-48c2-8702-a55d0b2716f6` | `094a64ec-5714-4e63-ad8e-648261cb96df` | `7f1232d7-c263-4a1f-8083-896988970a30` |
| macOS | `3689e739-53be-4aa1-8c63-8df776d57737` | `d6385fdf-7854-40c5-a6ef-435fed12b93d` | `0a2e19af-1182-4dd8-b1c0-003ba78826a8` |
| tvOS | `d82bba40-651d-4eb3-a21d-a8f5151c89fe` | `8ec4af64-457d-4ade-9c90-e1e5ae7a21ad` | `e1b0fa84-9100-40be-a797-2af1f3f6b9c1` |
| visionOS | `4b4c68b8-002f-4580-a9a2-1aa17f890040` | `93fc19c8-04b1-43c0-9605-709903e160de` | `bf57b2dc-9221-4985-ac1b-8fcb8322230b` |

- Release: AFTER_APPROVAL on all four (as 1.2).
- Copy: `metadata/whatsnew-1.3*.txt`, `metadata/description*.txt` (teaser in FREE, "Nine more
  lessons" in the unlock). Review notes: a "New in 1.3" paragraph with the purchase path
  (Learn → a locked lesson, or Home → Settings → Unlock everything, above Restore purchases).
- Screenshots: carried from 1.2, plus the APP_IPHONE_DUO set (5) on iOS. The lessons are not
  yet the first screenshot (roadmap item).
- IAP `de.kaikunze.kakuro.full` is APPROVED; it does not ride along.

## Left for Kai

1. Keyboard on a real iPad and Mac (checklist in `NEXT-RELEASE.md`). Simulators cannot sign it off.
2. Look at the Learn tab without the unlock: Innies & Outies open, the other three locked.
3. Submit: `PATCH reviewSubmissions/<id>` `{"attributes":{"submitted":true}}` for each of the four.
4. After approval: merge `release-1.3` into `main` and push to `origin` (justpuzzles).
