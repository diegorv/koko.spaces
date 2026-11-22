VERDICT: APPROVED

Re-review, round 2, of the fixes b5fccd7..51c5eb6 (c866d41, 670e2a7, 2d571ac, 59f9d45, 51c5eb6) on branch issue/13-snap-overlay-and-border-on-every-display.

## Previous findings

| # | Severity | Finding | Status | Evidence |
|---|---|---|---|---|
| 1 | major | Issue Comments section empty | resolved | 59f9d45 adds a `(build)` Comment at the Issue file's `## Comments`. It maps old name to new name for every test group in Notes line 32: ZoneOverlayModelTests "…or with the cursor on another display" and its `onTheSideDisplay` case, Issue 04's AW overlay test, the MembersOnEveryDisplayTests free drop and its `byDrag` case, CrossingDisplaysTests' Issue 06 drop and tall-window cases, DropTests' two cross-display drops, and the MainDisplayReadsTests border pin (Issue 09). It also says no guard counter stopped firing and lists the new tests and the three defaults taken. I checked that the new names exist in the tests, for example `DropTests.swift:220` "a ⇧ drop with the cursor on another display after…". |
| 2 | major | displays.md "Zones show only on the main display" contradicts the code | resolved | 670e2a7 retitles the behavior "Zones show and snap on the display under the cursor; build mode stays on the main display" and rewrites it. The template-picker part (Issue 14) and the panel and prompt parts are kept. The evidence now cites `ZoneOverlayModel.swift:21-43`, `zones(on:)`, `panelFrame(for:displays:)` and the current test names, and the text says a build-mode drag onto the AW is not hand-checked. 2d571ac removes the stale notes at displays.md:53 and README.md:67. |
| 3 | minor | Stale test names and sentences in five specs | resolved | Fixed at all five places the finding named: zones-drag-and-snap.md:202, displays.md:61-63, zone-resize.md:106, build-mode-and-templates.md:177 and focus-border.md:173. One more stale name, which the finding did not list, remains at zones-drag-and-snap.md:204 (new finding 1). |
| 4 | nit | Snap wrote the zone into the workspace shown on the display, not the owner | resolved | `WorkspaceState+Pointer.swift:83-85` now writes into `owner(of: grab.window)` after the optional `cross`, and the doc comment at :46-48 matches. The new test `CrossingDisplaysTests."a snap on the window's own display that shows another workspace writes the zone into its owner"` (A and B) sets up a window on the AW whose owner is the MacBook's workspace. It expects one restore, an unchanged owner, the zone placement in that owner, and the shown-there workspace's arrangements unchanged. The old code wrote into the shown-there workspace, which fails the last two expectations. I did not re-run the red step (source changes are not allowed here). |

## Acceptance criteria re-checked

- [met] Test first (SW-20): on fixture A with the MacBook showing workspace 1 and the AW showing workspace 2, a drag of a workspace 1 window with the cursor on the AW2724HF highlights the AW's zones. The drop without ⇧ makes it a member of workspace 2 with `.zone(id, display: AW)` in workspace 2's layout, workspace 1 has no placement for it, and one restore puts it inside the AW's visibleFrame (top at y = -1050 on plain fixture A; the inset is checked by `scripts/smoke.sh inset`). The same drop with ⇧ held, or with no zone highlighted, records a free placement. — The c866d41 change sits on this path: after `cross`, `owner(of:)` is the AW's workspace, so the placement still lands in workspace 2. `scripts/test-file.sh Tests/KokoCoreTests/CrossingDisplaysTests.swift` exit 0 (15 tests).
- [met] The tests listed in Notes are replaced, not weakened, and the Comments name each one. — The `(build)` Comment from 59f9d45 names each replaced test, old name to new name. The replacements were already verified in round 1. The test files involved pass: DropTests 14, MembersOnEveryDisplayTests 24, ZoneOverlayModelTests 12, CrossingDisplaysTests 15, all exit 0.
- [not met] Manual check after install (owner, in arrangements A and B; recorded in Comments): with "Displays have separate Spaces" on, dragging a window on the AW2724HF shows the zone overlay on the AW only, and the focus border appears around a snapped window there; `scripts/smoke.sh zones` and `scripts/smoke.sh inset` pass (displayplacer); by sight, the zones sit about 3-4 pt over the 58 pt bar on both displays, as on the MacBook today. In A, the owner snaps a window to the AW's bottom half, and the Comments record whether the border's outer half shows on the MacBook. — This is the owner's check after install, and the Comments record none yet. It does not hold back the verdict.
- [met] docs/spec/zones-drag-and-snap.md and docs/spec/focus-border.md describe snap, overlay and border on every display, each with its multi-display status. — Unchanged from round 1, plus the fixed evidence at zones-drag-and-snap.md:202 and focus-border.md:173. One stale test name remains (finding 1).
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 and `scripts/lint.sh` exit 0, both run here. The targeted test files listed below all exit 0. The full suite is deliver's to run.

## Findings

1. **nit**, `docs/spec/zones-drag-and-snap.md:204` and `:201`.
   - Line 204 still cites `DropTests.a drop with the cursor on another display after the dragged window was seen there moves it there`. That test is now "a ⇧ drop with the cursor on another display after…" (`DropTests.swift:220`).
   - Line 201 ("Drop with the cursor on another display", Issue 06) still says that a move centred on the other display moves the window "with a free placement". It does not say that this holds only for a ⇧ drop or one under no zone. Line 199 directly above gives the snap, so the page is not contradictory, only imprecise.
   - Fix: rename the test at :204, and in :201 add "with ⇧ or under no zone".

## Checks run here

- Typecheck: `swift build --build-tests` exit 0, `scripts/lint.sh` exit 0.
- `scripts/test-file.sh`, each read from its own exit status, all exit 0:

  | Test file | Tests |
  |---|---|
  | KokoCoreTests CrossingDisplaysTests | 15 |
  | DropTests | 14 |
  | MembersOnEveryDisplayTests | 24 |
  | ZoneOverlayModelTests | 12 |
  | ZoneResizeTests | 12 |
  | DragTrackerTests | 9 |
  | RandomSequenceTests | 4 |
  | KokoPlatformTests EnginePointerTests | 16 |
  | EngineRandomSequenceTests | 3 |

- The fixes change one Sources file (`WorkspaceState+Pointer.swift`, 9 lines, inside `drop()`) and add one test. No test is deleted or weakened. The doc edits stay in the specs this Issue's behavior changes, so there is no scope creep.
- `docs/decisions/future-candidates/classify-d1.md:25` and `classify-d2.md:11` link to the removed anchor `#zones-show-only-on-the-main-display`. They are past "Today (as-built)" notes, outside this Issue's files, and they already cite other renamed headings, so this is not a finding.
- Not checked: the red run of the new owner test, the full suite, and any hand check.

## Resolution

- Nit 1 accepted and fixed: `docs/spec/zones-drag-and-snap.md` now cites `DropTests.a ⇧ drop with the cursor on another display after the dragged window was seen there moves it there`, and the Issue 06 free-placement sentence reads "a move with ⇧ or under no zone whose dropped frame is centred there too". Doc-only; no source or test change.
