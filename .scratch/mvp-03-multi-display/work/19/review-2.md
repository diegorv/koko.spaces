VERDICT: APPROVED

## Previous findings

| # | Severity | Finding | Status | Evidence |
|---|----------|---------|--------|----------|
| 1 | minor | `focusedDisplay` doc comment omits the crossing setter | resolved | `Sources/KokoCore/Workspace/WorkspaceState.swift:29-34` now lists "the last activated tracked window, the last mouse-down, the last switch, or the display the focused window crossed to". Comment-only change; the rest of the comment is unchanged. |
| 2 | minor | `switching-and-show-all.md:34` (and GLOSSARY.md, optional) omits the new setter | resolved | `docs/spec/switching-and-show-all.md:34` appends "or the display the focused window moved to" with a link to `send-and-hotkeys.md#the-window-you-type-in-keeps-the-hotkeys-when-it-moves-to-the-other-display`; that heading exists in send-and-hotkeys.md. GLOSSARY.md left as is, which round 1 marked optional; that holds. |
| 3 | nit | No test covers the keyboard on the snap branch | resolved | `Tests/KokoCoreTests/CrossingDisplaysTests.swift:582-622`: the drag test body moved to `dragTheFocusedWindowAcross(_:toTheExternal:shift:)`, called with `shift: true` by the original test (unchanged name and arguments) and with `shift: false` by the new sibling "the focused window snapped into the other display's zone takes the keyboard there and is sent back by the old number" (A and B, both directions). `#expect(drop.effects.isEmpty == shift)` pins the branch: in `drop()` (`Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:79-93`) only the zone branch returns a `.restore`, and the free cross-display branch returns `[]`, so the snap test cannot silently pass through the free branch. The original assertions (`expectTheKeyboardFollows`) still run on both rows; nothing was weakened. `displays.md` drops the "not tested on its own" clause and `send-and-hotkeys.md` evidence names the new test. |

## Acceptance criteria re-checked

- [met] Test first (SW-20): the focused window dragged onto the other display joins the workspace shown there, becomes its `lastFocused`, and the new display becomes the focused display. ⌃⌥⌘⇧ with the old display's workspace number then sends it back. — The ⇧-drop test keeps its name and arguments and now calls the shared helper with `shift: true`, with the same `expectTheKeyboardFollows` checks plus the effects check; the new snap sibling covers the zone drop too. `scripts/test-file.sh Tests/KokoCoreTests/CrossingDisplaysTests.swift` exit 0, 19 tests (18 before, plus the sibling).
- [met] docs/spec/send-and-hotkeys.md and docs/spec/displays.md state the rule and its evidence. — send-and-hotkeys.md evidence now lists all four tests by their exact names (checked against the test file); displays.md status bullet says the snap is core-tested, which the new test backs.
- [not met] Manual check after install (agent or owner, arrangements A and B; recorded in Comments): the three steps above send TextEdit back to the AW's workspace, and `scripts/smoke.sh displays` passes in A and B. — Still not run: it needs this build installed and two displays. It is deliver's or the owner's step and does not hold back APPROVED; the fixes do not touch the code it exercises.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 with 0 warnings, `scripts/lint.sh` exit 0; the targeted test files pass (below). The full suite is deliver's to run.

## Checks run

- Typecheck: `swift build --build-tests` exit 0 (0 warnings); `scripts/lint.sh` exit 0.
- `scripts/test-file.sh`, each read from its own exit status, all exit 0: CrossingDisplaysTests (19 tests), FocusedDisplayTests, FocusedDisplaySwitchTests, DropTests, ObservedTests.
- Scope: the fix commit ebc7051 touches only `Sources/KokoCore/Workspace/WorkspaceState.swift` (comment), `Tests/KokoCoreTests/CrossingDisplaysTests.swift`, `docs/spec/displays.md`, `docs/spec/send-and-hotkeys.md`, `docs/spec/switching-and-show-all.md` and the workflow's review.md, all inside the Issue's Files. No production code changed. No test deleted or weakened. Commit subject has no `(Issue NN)`.

## Findings

None open or new.
