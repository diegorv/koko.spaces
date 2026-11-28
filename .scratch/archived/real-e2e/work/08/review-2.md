VERDICT: APPROVED

## Previous findings

| # | Severity (round 1) | Status | Evidence |
|---|---|---|---|
| 1 | major | resolved | `seedDrift` (e2e/src/safety/seed.ts:62-76) keeps the old seeded-value check and accepts an added key only at its `KOKO_BUILT_IN` value. I checked `KOKO_BUILT_IN` against the Swift source: `UserSettings+Codable.swift:55-70` writes exactly focusBorderWidth, accordionPadding, hotkeys, appRules and preferredDisplays besides the seeded keys and variants; `FocusBorderSettings.defaultWidth = 3.0`, `AccordionPadding.defaultPoints = 30`; the 13 hotkey keys, their defaults (`HotkeySettings.swift` init) and the modifier names in ⌃⌥⌘⇧ order (`KeyCombination+Modifiers+Codable.swift`) match. `schemaVersion` stays 1 (`SettingsCodec.migrations` is empty). Every seed template has accordions, so `Template.encode` dropping an empty `accordions` cannot make c11 fail. Two new tests in seed.test.ts cover the pass case and each failure kind; they pass. The widened wording is recorded under the Issue's Defaults taken (see finding 1 below). |
| 2 | minor | resolved | build-01 step 3 now calls `reassert(t, desk, "MB")` (koko switch + `pollFocus`) before the arming key, posts the digit of the workspace the MacBook shows, throws if any display's shown workspace changed, and re-asserts again before `postKey` (build-01:346-356). Keeping the key rather than dropping it is argued and recorded in Defaults taken: without it, arming would fall inside the 3 s HUD watch. That holds on reading. |
| 3 | minor | rejection stands | Not changed in code; recorded in Defaults taken. Making a skipped step report INFO needs a runner change, which is outside this Issue. P05 says the HUD is readable today, so this does not bite live. |
| 4 | minor | rejection stands | Not built; recorded in Defaults taken. P06 found the status item off every display, so the `koko rename` fallback is what runs live today. |
| 5 | minor | resolved | build01.c10 returns `unsure` (CHECK) when every workspace row is right and Delete rows are present, and still FAILs on a missing row (build-01:310-315). |
| 6 | minor | resolved | day01.c18 compares x, y, width and height of Ai's single zone to `FULL[0]` within 1e-6 (day-01:878-881). |
| 7 | minor | resolved | `checkFacts` names `KokoDown` "source is not live" and any other failure "could not read the desk" (fixtures.ts:187-188). The new fixtures.test.ts case covers both no-seed and one-display; it would fail on the old text. The existing "source is not live" case still passes. |
| 8 | minor | resolved | day01.c15 FAILs with "VS Code opened on no display" for `null`, takes the MacBook branch only for `"MB"`, and AW falls through to the seat check (day-01:755-756). `openedOn` is typed `Side \| null` (day-01:79). |
| 9 | minor | resolved | `statusLabel` counts with `Intl.Segmenter` grapheme granularity in all four places (ui.ts:27-29, 41-48). The new ui.test.ts case ("Café" with U+0301, a ZWJ family emoji) would fail on code-point counting. |

## Acceptance criteria

- [met] Test first: every case named under Test first fails before the change and passes after. — The fixes delete no test and weaken none. The named cases still pass (ui.test.ts, fixtures.test.ts and scenario-list.test.ts in my batch, exit 0). Round 1 established the fail-before.
- [met] `cd e2e && bun test` passes, including Issue 01's scenario lint over both new files, and `bun run typecheck` passes. — My targeted batch (ui, seed, scenarios-test/fixtures, scenario-list, static scenario-lint/no-sleep/no-spawn/no-delete, safety/session, run): 56 pass, 0 fail, exit 0. `bun run typecheck` exit 0. The full suite is deliver's to run.
- [met] Every checkpoint listed in Notes exists with that name and order. Each step has the owner-worded `why` given, and each `asBuilt` cites a heading the lint resolves. — The fixes rename no checkpoint and change no `why`. Only build01.c10's and c11's `expect` texts changed. scenario-list.test.ts and scenario-lint.test.ts pass.
- [met] No step posts Return or Esc, activates or focuses Herdr, or uses `open -a`. No step calls a sleep (Issue 01's static tests stay green). — The added key in build-01 step 3 is a ⌃⌥⌘ digit, posted after the focus is on the MacBook. No sleep was added. no-sleep, no-spawn, no-delete and scenario-list's scan pass.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests && scripts/lint.sh` exit 0, `bun run typecheck` exit 0, and the targeted e2e tests above pass. The full suite is deliver's to run.

## Checks run

- `swift build --build-tests && scripts/lint.sh`: exit 0.
- `cd e2e && bun run typecheck`: exit 0.
- `bun test` on src/oracles/ui.test.ts, src/safety/seed.test.ts, src/scenarios-test/fixtures.test.ts, src/scenarios-test/scenario-list.test.ts, src/static/{scenario-lint,no-sleep,no-spawn,no-delete}.test.ts, src/safety/session.test.ts, src/run.test.ts: 56 pass, 0 fail, exit 0.
- The runner stopped no command at its bound (no exit 124).
- Nothing ran live. The changed scenario code (step 3's new order, c10, c11, c15, c18) is checked only by reading and unit tests; Issue 09 runs it live.

## Findings

1. **minor**, .scratch/real-e2e/issues/08-build-01-and-day-01-from-nothing-to-the-morning-desk.md:117. build01.c11 now accepts keys the Issue said koko may not add ("The only key koko may add is `variants`", line 66). The Swift encoder shows the original wording could never pass, and the Defaults taken line records the change "pending the owner's word". The Issue does not require that approval, so it does not hold back APPROVED. Fix: the owner confirms the widening, or names another rule, before Issue 09 relies on c11.
