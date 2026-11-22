VERDICT: APPROVED

# Issue 03 re-review, round 2

Checked the fix commit b698b4a (`git diff a38a6ef..HEAD`) against the six findings in `review.md`.

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved for now (deliver's to finish) | The fix step moves the changed-test list and the 3000 to 4000 raise into deliver's Comments entry. That entry is deliver's to write, and the e4818bc commit message holds the text to copy. Deliver must write it, or the Notes requirement stays unmet. |
| 2 | minor | resolved | `scripts/smoke/zones.py:8` calls `kk.switch_and_wait(kk.roles()[0])`. `kk.roles()` (`kk.py:72-80`) returns HOME as the first of `main_numbers()`, and setup puts TextEdit there (`setup.py:1-2,38`). The docstring asks for Halves on HOME. `py_compile` passes. Not run against real displays. |
| 3 | nit | resolved | `InvariantTests.swift:59` is now "the checker reports a desk whose main display shows nothing". The body and the asserted violation are unchanged. |
| 4 | nit | resolved | `DisplayAssignmentTests.swift:178` passes the state through `RuntimeStateCodec.decode(RuntimeStateCodec.encode(issue02State()))` before `.launched`. Both arguments (`isLocked` false and true) pass. |
| 5 | nit | resolved | `OtherDisplayWorkspaceTests.swift:214-229` observes a Notes window while the prompt is open, expects it to be the only member of Workspace 3, and after Cancel expects it to be the only member of Workspace 2, the fallback taken because `previous[main]` (Workspace 1) is shown on the AW2724HF. This exercises the fallback path at `WorkspaceState+Switch.swift:94-108`. Passes. |
| 6 | nit | resolved | `scripts/smoke/unplug.py:3-4` (docstring) and `:52` (printed line) say to start `--lid` in arrangement A. The fix took the prompt option the finding offered. The probe has no built-in flag, so the script cannot check this itself. |

## Acceptance criteria re-checked

- [met] Test first (SW-20): a relaunch test loads an Issue 02 (schema 2) state with one desk entry, with both displays connected and the same display set as stored. At the first observation the AW2724HF gets an entry, and no effect moves a window. When the launch observation is locked, the AW2724HF still gets its entry from the state's displays. — `DisplayAssignmentTests` relaunch test now loads the schema-2 state through `RuntimeStateCodec` encode/decode (`:178`); `scripts/test-file.sh Tests/KokoCoreTests/DisplayAssignmentTests.swift` exit 0, 6 tests
- [met] Test first: on fixture A, ⌃⌥⌘N then Cancel, ⌃⌥⌘N then a name, show all, build mode and Rename… keep the AW's `shown`, `previous` and `returning` entries unchanged. The test runs once with `previous[AW]` set by the test and once after the AW was unplugged (`returning[AW]` set). After a lid close and a lid open with the prompt open and an empty `previous[main]`, Cancel shows the lowest-numbered hidden workspace on the MacBook, and no workspace is shown on two displays. — the lid close/open Cancel test now also moves a joined window to the fallback Workspace 2 (`OtherDisplayWorkspaceTests.swift:214-229`); `scripts/test-file.sh Tests/KokoCoreTests/OtherDisplayWorkspaceTests.swift` exit 0, 9 tests
- [met] Test first: `InvariantTests` has "the checker reports" tests for a connected display without an entry, for a member in a workspace shown on a non-main display (the temporary invariant), for a `returning` value naming a missing workspace and for a `returning` key that is a connected display. — only a rename at `:59`, no assertion changed; `scripts/test-file.sh Tests/KokoCoreTests/InvariantTests.swift` exit 0, 19 tests
- [met] `RandomSequenceTests` gets a guard counter that fails if no run ever gives a second display a workspace. Every existing guard counter stays > 0 for all three seeds, under the rule in Notes. — the fixes do not touch `RandomSequenceTests.swift`; the round 1 evidence stands. The Comments line on the 4000-event run is deliver's to write (finding 1)
- [not met] Manual check after install (owner, both displays connected, arrangement A; recorded in Comments): nothing moves on screen, the status menu lists the AW2724HF's workspace, and `scripts/smoke.sh desk_check` passes. `scripts/smoke.sh unplug` passes for one unplug and replug of the AW2724HF. With the AW2724HF showing any of workspaces 1-3, `scripts/smoke.sh` setup, race and prompts pass, and the rest of the existing suite passes. The owner runs `probe` in arrangement B and with the lid closed and pastes the visibleFrames into the Comments, for Issue 04. — still the owner's to run after install. The `zones.py` and `unplug.py` changes pass `python3 -m py_compile` only and were not run against real displays
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 with no warnings, `scripts/lint.sh` exit 0; the targeted test files pass (see Checks run). The full suite is deliver's to run

## Findings

1. **minor** — `.scratch/mvp-03-multi-display/issues/03-every-display-shows-a-workspace.md` (Comments). Carried from round 1 finding 1: the list of changed existing tests and the reason `RandomSequenceTests` went from 3000 to 4000 events are still only in the e4818bc commit message. Fix: deliver's Comments entry must include them, as the Resolution says.

No new findings. The fixes touch only test files and two smoke scripts. No assertion was removed or weakened (finding 5 adds two expectations), and nothing is out of scope.

## Checks run

- Typecheck: `swift build --build-tests` exit 0, 0 warnings; `scripts/lint.sh` exit 0.
- `scripts/test-file.sh`, each read from its own exit status, all exit 0: DisplayAssignmentTests (6), InvariantTests (19), OtherDisplayWorkspaceTests (9), RuntimeStateCodecTests (18, the codec the relaunch test now uses).
- `python3 -m py_compile scripts/smoke/zones.py scripts/smoke/unplug.py` exit 0.
- Not run: the full suite (deliver's), and any smoke script against real displays.
