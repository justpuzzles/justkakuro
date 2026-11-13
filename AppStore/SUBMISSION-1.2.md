# Just Kakuro 1.2: submission runbook

State on 2026-11-13: **staged on all four platforms, not submitted.** Built from
branch `platform-audit` (main + the Mac/TV/Vision audit fixes), 1.2 (10).

| Platform | 1.2 version id | Build 10 id | Draft review submission |
|---|---|---|---|
| iOS | `3b855f6a-a0d8-4511-a61c-7cce713ad6f0` | `08be3996-4c89-4cec-a39b-25aec45b6ccc` | `4a6572ad-d962-41e8-8873-9bfe54581974` |
| macOS | `2660c9fb-546e-4627-904e-fe7078746b67` | `cfc56acb-4cdb-47cf-b0de-632e077ae00b` | `7c09f395-ead5-42c6-8ba5-ad04b588b1c9` |
| tvOS | `b04b3e31-9865-41f5-9617-3c25db56b2d1` | `4a82cf60-1f7e-475d-9485-43b554b71fa4` | `46582735-ded7-4b86-8d9b-274b2e28ffd7` |
| visionOS | `0daf74a8-a6df-4e40-87fd-f7517a6a588f` | `e1cdeb33-9132-4c5b-853c-c055c3e5e90e` | `1c9c17dd-0a3d-496a-a45e-d9c11ecc4978` |

All four drafts and versions read `READY_FOR_REVIEW` (Apple's readiness check
passed). Release type `AFTER_APPROVAL`.

## Done
- Versions created by API, copyright 2026 Kai Kunze; ASC carried description,
  keywords, screenshots and URLs over from 1.1.
- What's New per platform from `AppStore/metadata/whatsnew-1.2*.txt`.
- The macOS description replaced with `description-macos.txt` (the keyboard
  sentence now names Cmd-Z and Shift-Cmd-H instead of "the whole thing").
- Review notes: a "New in 1.2" paragraph per platform ahead of the 1.1 notes.
- Builds archived with cloud signing (`build/archive-1.2-10.sh`, ignored; key
  ids read from studio/appstoreconnect/credentials.txt), inspected (1.2 (10),
  privacy manifest, no `.storekit`, no debug flags, Mac sandboxed without
  `network.client`), validated, uploaded, `VALID`, attached.
- The IAP `de.kaikunze.kakuro.full` is APPROVED; it does not need to ride along.

## Left for Kai
1. Submit each draft (web, or `PATCH reviewSubmissions/<id>`
   `{"attributes":{"submitted":true}}`).
2. After approval: merge `platform-audit` into `main` and push.
