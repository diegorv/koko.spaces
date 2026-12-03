# 06 discovery: the random sequence test checks that effects and stored visibility agree

Lines at eb97bf0a. Tests only. Issue 11 of logging-audit is resolved and landed, so its reducer lines are already in these numbers. Re-read the sites below if the log-architecture Issues 02 or 03 land first.

## Disagrees with the spec

- The brief expects a quit to restore parked windows "while keeping them stored as parked". The code does not: `restoreEveryParkedWindow` writes `.shown(frame: lastShown)` beside each restore (`WorkspaceState+ShowAll.swift:39-40`), and `quit` calls it after `cleanShutdown = true` (`WorkspaceState+Relaunch.swift:279-284`). So a quit needs no exemption.
- The spec says each restore is "stored as shown at that frame". A window can get two effects in one step, and the executor keeps the latest (SW-12, `docs/swift.md:35`). The check must therefore compare the last restore-or-park of each window, not every effect.
- A `park` carries a position, not a frame (`Effect.swift:15`). For a park the check can only say "stored as parked"; the frame it keeps (`lastShown`) is not in the effect.

## Files that change

- New `Tests/KokoCoreTests/Support/EffectVisibility.swift` (SW-42, SW-30): one function from `(effects, state)` to a list of disagreement strings, so the 977-line test file does not grow by a helper. A test file may not hold helpers for other suites.
- `Tests/KokoCoreTests/RandomSequenceTests.swift`: in the 20,000-step test (`:162-171`, test at `:72`) after the invariant block, call the helper and `Issue.record("seed \(seed), step \(step), \(event): ...")` then `break`, as the invariant block does. Count windows checked and windows with two effects; `#expect` both above zero at the end (`:466-541` style) so the check cannot pass empty.
- `Effect` (`Sources/KokoCore/Events/Effect.swift:11-28`): `restore(window:binding:frame:)`, `park(window:binding:position:)`, `focus(window:binding:)`, `activateKoko`, `movePointer(to:display:)`, `announce(String)`. Only restore and park matter. `Visibility` (`Visibility.swift:3-6`): `.shown(frame:)`, `.parked(lastShown:)`.
- `handle` itself, after `apply` and the accordion pass, writes only `barMovedFrom = nil` and `unansweredRestore = frame` from restores (`WorkspaceState+Handle.swift:43-49`). It never writes `visibility`, so the 14 files stay the only writers.
- Not changed: `RandomEngineRun.swift`. It drives the same `handle` through fakes and records effects at `:861`; a reducer-level disagreement shows in the core test already. It has its own generator (995 lines), so a second copy is cost without a new fault class. Revisit only if the Engine ever edits state after `handle`.

## Plan (tests first, each seen failing)

1. Write the helper and the call. Last effect per window decides (a restore after a park wins, and the reverse). For a window whose last effect is a restore: `state.windows[key]?.visibility == .shown(frame: frame)`. For a park: `.parked`. A key missing from `state.windows` is a failure (no exemption was found, see below).
2. Run the 20,000-step test on seeds `1, 42, 20_261_117` (`:72`, the seeds are the `@Test` arguments). If it fails on today's code: the Issue stops, and the report gives seed, step, event, window and both values; file a `needs-triage` Issue (spec `:96`). Do not add an exemption to get green.
3. If green, prove it bites. Each is a temporary edit, seen failing, then reverted before the commit: delete `windows[key]?.visibility = .shown(frame: frame)` in `WorkspaceState+Zone.swift:118`; change `.parked(lastShown: frame)` to `.shown(frame: frame)` in `WorkspaceState+Send.swift:169`; write `frame` instead of `moved` in `WorkspaceState+Observed.swift:519`. Commit as `test:`.

## Defaults taken (open questions)

- Only the 20,000-step test gets the check, as the spec says. The 8,000-step test (`:625-642`) and the 1,000-step `run` (`:963-973`) stay as they are.
- A window absent from `windows` after the step is a failure. Reading found no site that forgets a window and names it in the same step (`forgetWindow` at `WorkspaceState+Membership.swift:153`, `release` at `WorkspaceState+WaitingPlaces.swift:46`, both run from the observed and launch paths before effects are built). Keys are never reused (counters, SW-43).
- The check is a function returning strings, not `#expect` inside the helper, so the failure carries the seed and step like the invariant block (SW-47).

## Candidate exemptions, by reading every `.restore(` and `.park(` site

Site by site (restore, then visibility write beside it), all agree: `Switch.swift:343-345` and `:350-352` (`assertDesk`); `ShowAll.swift:39`; `Variants.swift:96-98`; `Delete.swift:109-111`; `Send.swift:162-166` and `:169-171`; `Zone.swift:118-119`; `Activated.swift:154-159`; `BuildMode.swift:119-120`; `Pointer.swift:194-195`, and `:130-132` for a free drop (the two `cross` branches at `:111` and `:123` write through `cross`, `Membership.swift:124`); `Observed.swift:519-528` (`keepBelowBar`) and `:480-484` (`putBack`); `Accordion.swift:108-109` and `:131-132`. Park sites that write no visibility (`Observed.swift:426`, `Relaunch.swift:154`, `Switch.swift:358`) are guarded by a window already `.parked`.

- Quit: no exemption (above). Deliberate, per `Relaunch.swift:270-277`: "every parked window ... is restored", the next launch "parks the rest again".
- Drag drops that return `[]` when `placed == grab.frame` (`Pointer.swift:111, :123, :132`): no effect, so nothing to check. Deliberate.
- Accordion replacing a restore's frame in place and writing the same frame (`Accordion.swift:108-109`): agrees. Deliberate (doc at `:80-86`).
- Two effects for one window with the later one not matching the later state write: possible in `Observed.swift:369-436` and `Relaunch.swift:170`. There `keepBelowBar` runs after the other moves have written state, yet its restore is listed first. If it moves a window that another move restored, the executor ends on the other frame while the state holds the lower one. Relaunch's comment (`:168-169`) says the moves already put their windows below the bar. Looks like a latent bug, not a deliberate exemption; the check decides, no code reading proves it.
- `isLeftAlone` windows: `assertDesk` skips them (`Switch.swift:331`); only quit restores them, and it writes shown. No exemption.

Invariant exemptions (`WorkspaceState+Invariants.swift:66-105`): invariant 4 is skipped for left-alone windows, after a clean shutdown and while a desk re-assert is pending (`:77`); show all forbids `.parked` (`:86`); a parked `lastShown` must lie on a known display (`:95`). They compare the desk with visibility, never effects with visibility, so none of them carries over to this check.

## Risks

- The spec at `:163` says whether the check passes today is unknown. A red run is a finding, not a defect of the Issue.
- The random generator reads effects to move its own windows (`Tests/KokoCoreTests/Support/RandomEvents.swift:738-758`), so a bad effect changes later events. The first failing step is the one to report.
- Pending Issues in the same test file: none found that edit `RandomSequenceTests.swift` besides `zone-layout-editor` Issues 01 and 03 (both `needs-triage`, they add counters at the end of the same test). log-architecture Issues 02 and 03 (`ready-for-agent`) and bug-audit-2026-11-30 Issue 09 touch the reducer files read above; this Issue edits none of them.
- Not verified: nothing was built or run.
