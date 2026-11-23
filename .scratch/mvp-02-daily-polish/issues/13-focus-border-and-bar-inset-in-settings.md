# 13: Focus border and bar inset in Settings

**What to build:** The Settings window gets the focus border's colour and width and the bar's top inset. Border changes apply at once; the inset applies after a relaunch, and the window says so next to the field. Values are saved to `settings.json`.

**Blocked by:** 12

**Status:** resolved

**Notes:**

- The focus border today is built once at launch, and only when a colour is set; "no colour, no border". A live change must create, update or remove the border service while koko runs. Keep "no colour" as a way to turn the border off.
- A live inset change would recompute every display's visible frame, every zone and re-fit zoned windows; the owner chose relaunch instead.
- Width has a sensible range (the existing settings parser clamps it); the field enforces the same range.

- [x] Test first (SW-20): updating border settings yields the new border model; clearing the colour removes it.
- [ ] **Will be done in `.scratch/daily-workflow-gaps/issues/21-the-open-hand-checks-of-mvp-02-and-mvp-03.md`.** Manual check after install: change colour and width and see the border change at once; change the inset, relaunch, see the bar gap change.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-21, branch `issue/13-focus-border-and-bar-inset-in-settings`: the Settings window edits the focus border's colour (with an on/off toggle) and width, applied live by creating, updating or removing the border service, and the bar's top inset, applied after a relaunch; values are written to `settings.json`. Fix round: the border toggle keeps its last colour when turned off and on again (until koko quits). Tests: `swift build --build-tests` exit 0, `scripts/lint.sh` exit 0, `scripts/test-file.sh Tests/KokoCoreTests/UserSettingsTests.swift` exit 0; full suite at f04cb3c: 420 tests in 51 suites passed, 0 failed. Reviews: round 1 APPROVED, round 2 APPROVED (claude). Hand checks still to do, besides the manual criterion above:
  - Type a refused value (out of range) in the width or inset field: the field resets to the last saved value.
  - Turn the border toggle off and on again: the border comes back with its last colour (kept until koko quits).
- 2026-11-21, smoke on the real Mac (MacBook Air + AW2724HF above, build of main at ed680c5 installed): the width field and the border toggle apply live (width 4 → 10 grows the border, off removes it, on brings it back). **Not written**: `settings.json` kept width 4 and the colour, and after a relaunch the window showed the file's values again, because `LiveSettingsFile.save` (`Sources/KokoPlatform/Settings/LiveSettingsFile.swift:83`) writes only the templates of the settings it is given and keeps the rest from disk. So the inset never reaches the next launch and this criterion fails. The colour well was not driven.
- 2026-11-21, smoke on the real Mac (MacBook Air + AW2724HF above, main at 7631a67 installed, Issues 19 and 20 in): after Issue 19, the inset reaches the next launch: set to 60 in Settings, relaunched, zoned windows start at y=93 instead of 87 (`smoke.sh zones`), and width 6 was kept too. The colour well is still not driven, so this criterion stays open for the colour.
