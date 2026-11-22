VERDICT: APPROVED

# Issue 04 re-review, round 2

Checked the fix commit 230a4bd (`git diff b101571..HEAD`): `MembersOnEveryDisplayTests.swift`, `RescueTests.swift`, `docs/spec/README.md`, `docs/spec/displays.md`, `docs/spec/zone-resize.md` and the `## Resolution` in `work/04/review.md`. No source file changed in the fix round.

## Previous findings

| # | Severity | Status | Evidence |
|---|---|---|---|
| 1 | minor | resolved | `docs/spec/displays.md:117` (interim paragraph) and the "A display change keeping each display's workspace" line under Not covered now state that a minimized or app-hidden AW2724HF window leaves its workspace on a change that keeps the AW connected, until Issue 07. The new test `a minimized AW2724HF window loses its workspace on a resolution change and rejoins the new one there` walks the whole path: no `.park` for Notes, owner still Workspace 2 with display = MacBook after the change, forgotten at the next observation, then rejoins with a new key, on the AW, owned by the AW's new workspace (not Workspace 2). Invariants checked after each step. The Issue's Comments do not hold the note yet: the fix report leaves it to the deliver comment (finding 2 below). Whether a left-alone window should keep its display stays an owner question, as the review offered. |
| 2 | minor | resolved | `docs/spec/README.md:67` says windows on every display are members of the workspace shown there, and keeps switching (Issues 09/10), moves (06), zones (13) and the parking corner (05) as main-only with their Issue numbers, which match the Issue files in `.scratch/mvp-03-multi-display/issues/`. |
| 3 | minor | resolved | `docs/spec/zone-resize.md:128` now says "a member of a workspace some display shows", matching `zones-drag-and-snap.md:99`. |
| 4 | nit | resolved | `RescueTests.swift:119` expects exactly `[.park(window: key, binding: binding, position: CGPoint(x: 1511, y: 981))]`, the main display's park point used by `ActivatedTests`, `DeleteTests` and `BuildModeTests` with the same fixture. It replaces a `compactMap` plus count check, so the assertion is stricter, not weaker. |
| 5 | nit | resolved | `expectInvariantsHold(state)` added after `setBuildMode(true)` (`MembersOnEveryDisplayTests.swift:283`), after `showAll` (`:353`) and after the show-all `delete` (`:357`). |
| 6 | nit | resolved | New test `⌘H, then ⌘Tab to a shown member of the AW2724HF's workspace changes nothing` (`MembersOnEveryDisplayTests.swift:471-483`) observes `notes(isAppHidden: true)` on the AW, checks it is left alone and still shown, then sends `.activated(pid: 502, focusedWindow: 21)` and expects `[]`, an unchanged desk and the invariants. |

No test was weakened or deleted. The fix touched only the files the findings named, plus the workflow's own `review.md`.

## Acceptance criteria re-checked

- [met] Test first: on fixture A, ending show all with a switch on the MacBook, with `setBuildMode(true)` and with ⌃⌥⌘N parks the AW's hidden windows, and the invariants hold after each. During show all, deleting a hidden workspace whose windows are on the AW, then switching on the MacBook, restores those windows on the MacBook, and the invariants hold. — The invariants are now checked after `setBuildMode(true)`, `showAll` and the show-all delete (finding 5). `MembersOnEveryDisplayTests` passes (19 tests, exit 0).
- [met] Test first: ⌘H, then ⌘Tab to a parked member of the AW's workspace, yields no effect and no `.activateKoko`. — The existing parked case still passes, and the shown, left-alone ⌘H path now has its own test (finding 6).
- [met] Test first (interim): on fixture A, unplugging the AW, a frame change of the AW with the AW still connected, and a lid close each hide the AW's workspace, park its windows on the new main and keep every member. After the lid close, the MacBook's workspace shows on the AW. — The three-case test still passes with windows that are not left alone. The left-alone exception on a frame change is documented in `docs/spec/displays.md:117` and pinned by the new test (finding 1); its note in the Issue's Comments is deliver's (finding 2 below).
- [met] The main-only tests listed in Notes are replaced by their per-display versions, and the Comments record why. — The replaced `RescueTests` unplug test now pins the exact park point (finding 4); the Comments already list it. `RescueTests` passes (exit 0).
- [met] The listed docs/spec files state the new rules, the interim behaviours in Notes, and each behaviour's multi-display status. They no longer say that windows on another display are untracked, never parked, never grabbed or missing from `koko state` (for example `switching-and-show-all.md:208`, `zones-drag-and-snap.md:205`, `koko-state.md:55`, `focus-border.md:166` and `:170`). — `README.md`, `zone-resize.md` and `displays.md` fixed as above. One status line still reads as main-only for drag (finding 1 below), a minor wording issue that does not say the other display's windows are untracked or never parked.
- [not met] Manual check after install (owner, MacBook plus AW2724HF in arrangement A; recorded in Comments): `scripts/smoke.sh desk_check` passes with windows shown on both displays, and setup, parking, zones, prompts and race pass. A window opened on the AW stays visible after a switch on the MacBook, and `command koko state` lists it in the workspace `kk.shown_on(<AW key>)` names. — Owner-only, still not run; unchanged by the fixes.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 and `scripts/lint.sh` exit 0, run here. The test files the fixes changed pass: `MembersOnEveryDisplayTests` and `RescueTests`, each exit 0 via `scripts/test-file.sh`. The full `swift test` is deliver's to run.

## Findings

1. **minor**: `docs/spec/displays.md:272`. The multi-display status line "Drag, zones, zone resize, build mode, focus border ...: main display only" still lists drag as main-only, while a mouse-down over a shown member of the AW's workspace now arms a grab and a free drop there records `.free(droppedFrame, display: AW)` (the Issue's criterion, `zone-resize.md:128`, `zones-drag-and-snap.md:99`). Same kind of stale line as round 1's findings 2 and 3, missed in round 1. Fix: say that a drag arms and drops free on any display (core-tested on arrangement A in `MembersOnEveryDisplayTests`), and keep zones, zone resize, build mode and the focus border as main-only with their Issue numbers (12/13, 14, 16).
2. **nit**: `.scratch/mvp-03-multi-display/issues/04-windows-on-every-display-are-members.md:96`. The Comments do not yet record the left-alone exception of round 1's finding 1 (until Issue 07) or the owner question it leaves open. The fix report puts it in deliver's comment. Fix: deliver adds it.

## Checks run

- Typecheck: `swift build --build-tests` exit 0; `scripts/lint.sh` exit 0.
- `scripts/test-file.sh Tests/KokoCoreTests/MembersOnEveryDisplayTests.swift` exit 0 (19 tests); `scripts/test-file.sh Tests/KokoCoreTests/RescueTests.swift` exit 0.
- Not run: the full `swift test` (deliver's) and the smoke scripts (owner's Mac).
