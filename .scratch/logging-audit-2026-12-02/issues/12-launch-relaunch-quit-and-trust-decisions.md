# 12: A launch, a relaunch, a quit and every trust change leave a line in the day file

**Status:** needs-triage
**Blocked by:** 05, 10

**What to build:** koko writes one launch summary line that says whether it resumed, started fresh or discarded a damaged state, one relaunch summary line with a fate for each persisted window, and a quit line that names the restores that did not finish. Launch stops and waits, trust transitions, the `tccutil` exit status and the second-instance case also reach the day file. The core-side relaunch fates use the notes of Issue 10; the platform-side lines go through the `EventLog` routing of Issue 05.

Source: logging audit 2026-12-02 ([report](../report.md), section 8, Issue 12)
Decisions: D1 (decided by the owner: the private part reaches the day file in a separate `private` field, printed only with `koko log --private`); D2 (decided by the owner: `.info`/`.debug` rows go to the `debug-*.jsonl` tier); D4 (recommended, open at triage: new prefix-free lines in `events`, the `processed` line untouched); D6 (recommended, open at triage: reasons from `DecisionNotes`); D8 (recommended, open at triage: a process-wide sink for the services that are not injected); D11 (recommended, open at triage: indexes public, names private in the quit line)

## Problem and evidence

Today a launch that goes wrong looks the same in the day file as one that went right. The `launched` event is written as `#<n> launched queued <q> effects <k>`, and the trust, quit and mirror lines are bare `Logger` calls that never reach a file (P1-04 in the report; Issue 05 routes them). Lines below are `events` at `.notice` unless the row says otherwise; `R` rows need Issue 05 first. All rows are rare, one per run or per transition.

Engine and platform rows:

| ID | Where | Silent today | Proposed line | Level, file |
|---|---|---|---|---|
| P1-18 | `Sources/KokoPlatform/Engine/Engine+Launch.swift:27-28` | `guard !mirrors.blocked else { return }` ends the launch task. `launching` stays set, so no later grant launches, koko stays not ready and every CLI mutation answers `notReady`. The only trace is a HUD text | `launch stopped: variant mirror blocked` | `.fault`, Y |
| P1-19 | `Engine+Launch.swift:16`, `:29-36`, `:55-66` | The launch waits without a line: untrusted, or the window list unreadable and retried every `windowListCheckInterval` | `launch waiting: <untrusted/window list unreadable> attempt <i>`, the first attempt and every 10th | Y |
| P1-25 | `Engine+Termination.swift:16-35`; `Sources/KokoSpaces/AppDelegate.swift:18-24`; `WorkspaceState+Relaunch.swift:271-276` | The quit timeout says only that restores were unfinished, in the unified log. A nil engine answers `terminateNow` with no restore; the quit rule is skipped when koko never launched. The arrangement line prints the combination and the profile name as public | `quit <n> restores <r> unfinished [<k>...] in <ms> ms`; `quit skipped: <not launched/no engine>`; the arrangement line with the profile index public and the names in the private part | Y |
| P1-26 | `Engine+Trust.swift:14-32`; `Sources/KokoPlatform/Trust/LiveTrustSource.swift:58-93` | A first untrusted reading writes nothing; a first trusted reading is called a grant; grant and revoke are unified-only; starting and stopping the poll is silent | `trust <untrusted/trusted/revoked> (<first reading/change>) polling <on/off>` | R |
| P1-27 | `Sources/KokoPlatform/Setup/TCCAccessibilityEntryResetter.swift:15-21` | "reset" is logged before `tccutil` runs; the exit status is never read | `tcc reset started`, then `tcc reset exit <status>`; the bundle id is private | R |
| P1-28 | `Sources/KokoPlatform/Launch/SingleInstance.swift:14-17`; `LiveInstanceDetector.swift:15-25`; `Sources/KokoSpaces/KokoSpacesApp.swift:93-97` | The second copy logs no pid and exits; the running copy handles the show request silently, and does nothing when it is already trusted | `second instance pid <p>; running pid <q> asked to show`; `show request ignored: trusted` | R |

`LiveInstanceDetector.swift:15-25` was not opened by the audit. The refused copy exits without opening the day file, so the line that can reach it is the running copy's `show request from pid <p>`; the request has to carry the sender's pid.

Core rows (relaunch reducer, through the notes of Issue 10). A bare file name is under `Sources/KokoCore/Workspace/` and `Relaunch.swift` means `WorkspaceState+Relaunch.swift`:

| ID | Where | Silent today | Proposed line | Level, file |
|---|---|---|---|---|
| P1-20 | `WorkspaceState+Handle.swift:55-60`; `Engine+Launch.swift:37-48` | Resume, fresh start and a damaged state treated as fresh (no main display, nothing shown) are decided silently; `launched` has no payload | `launch <n> <resumed/fresh: no state/fresh: damaged (no main/nothing shown)> workspaces <w> windows <k> places <p> variants <v>` | Y |
| P1-21 | `WorkspaceState+Relaunch.swift:96-110`; `WorkspaceState+WaitingPlaces.swift:188-219` | Each persisted window is re-matched, turned into a waiting place or forgotten, unlogged. Not live has three causes (no running app with that pid, process start drifted over 0.5 s, window id not in the list); forgotten has two (no bundle id, process alive without the window) | `relaunch window <k> pid <p> -> <rematched/waiting place/forgotten: <reason>>` and one count line | Y |
| P1-22 | `Relaunch.swift:67`, `:75-76`; `Sources/KokoPlatform/BootSession/BootSessionReader.swift:14-27` | `isSameBoot` trusts every persisted pid or none. An unreadable boot id is 0, and a persisted 0 equals it, so a real reboot reads as the same boot | `relaunch boot <same/other> state <id8> now <id8>`; `.error` when either id is 0 | Y |
| P1-23 | `Relaunch.swift:71-94`, `:114-120`, `:172-193`; `Handle.swift:306-320` | Repairs are silent (show all or build mode forced to normal, displays given workspaces); a locked or display-less launch observation is ignored; visibilities are overwritten from CoreGraphics; windows first seen at launch are not tracked | `relaunch repaired <view normal from showAll/...>`; `launch observation ignored: <locked/no displays>`; `relaunch visibility window <k> <shown->parked/...>` | Y; the per-window visibility line is `.debug` |
| P1-24 | `Relaunch.swift:210-238` | The rescue pass returns `[]` with no main display and skips windows without a line | `relaunch rescue skipped window <k>: <reason>` | Y |
| P2-92 | `Sources/KokoCore/Displays/Display.swift:22-24` | `name` and `isBuiltIn` are not persisted, so the built-in panel may read as unclassified before the first observation | a field on the P1-20 line; text picked at triage | Y |

P2-92 is unconfirmed: the audit did not establish that an event can reach `chooseProfile` before the first observation. The first step is to find out; if the Engine guards the path, drop the field and say so in Comments.

Multi-display status. The owner has not hand-tested more than one display for these behaviors, and no real two-screen trace of any line exists.
- Untested on two displays: P1-23 (a shown window whose centre is on no display becomes parked, a parked one on a display becomes shown), P1-24 (rescue with no main display), P2-92.
- Independent of the display count: P1-18 to P1-22, P1-25 to P1-28.

## Acceptance criteria

- [ ] One launch summary line per run with the branch it took (`resumed`, `fresh: no state`, `fresh: damaged ...`) and the counts. It is separate from the `launch pid ...` record Issue 01 writes first.
- [ ] One relaunch summary line (counts of re-matched, waiting and forgotten windows) and a per-window fate with a closed reason, for the three not-live causes and the two forgotten causes of P1-21.
- [ ] A blocked variant mirror writes `launch stopped: variant mirror blocked` at `.fault`; a launch that waits writes its first attempt and every 10th.
- [ ] A quit writes `restores <r> unfinished [<k>...]` with the window keys; a timeout, a quit before launch and a missing engine each write their own line. The arrangement line has the profile index in the public part and the names in the `private` field.
- [ ] Trust writes one line for the first reading and one for each change; `tccutil`'s exit status is written; the running copy writes the pid of a second instance's show request.
- [ ] A boot id of 0 on either side writes the `.error` line of P1-22.
- [ ] The `processed` line is byte-identical. No new line starts with `#<digits> `, `hotkey `, `url `, `announce on` or `dropped park of window`. The oracle fixture test shows each new line parses as `other`.
- [ ] Tests, written first and seen failing: relaunch reducer notes (one per fate and per repair); an Engine launch with a blocked mirror that reads the line back through the recording sink; the termination timeout, with the unfinished window keys in the line.
E2E: quick

## Comments

- 2026-12-02: Filed from the logging audit at 62443f28. Line numbers are at that commit. Not reproduced live.
- 2026-12-02: Re-checked at 62443f28: `Sources/` is unchanged since the audit's 1af3eea8 and every cited range exists. The report gives no level for the quit timeout line; the audit's work note proposes `.error` for it.
