# Validation of logging-audit Issues 10 and 11

Read-only review, 2026-12-02. `git diff 1af3eea8 HEAD -- Sources` is empty, so the audit's line numbers still hold. I read Issues 10 and 11, the README, report sections 5.4 L, 6.1-6.3 and D6, slice note `work/core-command-resolver.md` (sections 2-4) and `work/core-handle-switch.md` (gaps 07-13), ADR-0002, ADR-0006 and `scripts/lint.sh`. I opened every code site that either Issue's value depends on. The only koko command I ran was the read-only `koko log`, over the day files from 2026-11-28 to 2026-12-02: 5,163 lines, 118 of them socket lines.

## What the day files hold today (`koko log`)

- **Socket refusals.** None in 5 days. All 118 socket lines are `ok`. Five are `switch -> ok rev R …` with no `changed`, and those are already recognisable as no-ops.
- **Switch volume.** 674 switch-family `#n` lines in 5 days (`switchToNumber` 657, `switchToOwnDisplay` 11, `switchTo` 4, `switchToPrevious` 2), about 135 a day. This is the owner's main action.
- **Unexplained zero-effect switches.** 30 of those 674 end in `effects 0` with `shown` unchanged. Examples:
  - 2026-12-01T20:25:32Z `#409 switchToNumber 5 … effects 0`;
  - 2026-12-01T22:35:44Z `#541 switchToNumber 5 … effects 0`.
  - By code reading, a switch with no display named gives at least one effect (a `focus`, `activateKoko` or `movePointer`). The two exceptions are a refusal at `WorkspaceState+Switch.swift:53/63`, or a re-assert of the same workspace with no pointer move. `pointerFollowsDisplay` was `true` at both times.
  - The file cannot tell these apart. The `shown` lists hold workspace ids while the event names a number, so the reader cannot even map 5 to an id.
- **Switches before launch.** Four `#0 switchToNumber N … shown [] -> [] effects 0` lines: a URL that started koko before it had launched. That is P1-16 (Issue 07), and `#0` already gives it away.
- **Successes that also read `effects 0`.** `rename N effects 0` (11 lines), `setAccordion … effects 0`, and five `chooseTemplate … effects 0`. A success and a refusal look the same.

## Issue 10: claims checked against the code

| Claim | Verdict | Evidence |
|---|---|---|
| KokoCore cannot log (ADR-0002 and the ADR-0006 lint) | PARTIAL | ADR-0002 forbids I/O. `scripts/lint.sh:13` forbids only AppKit, SwiftUI, Cocoa, Carbon, ApplicationServices and ServiceManagement; `import os` is not linted. KokoCore imports only Foundation and CoreGraphics today |
| The core refusals in the P1-17 table return `[]` and read `effects 0` | CONFIRMED for most | `Handle.swift:98, 102, 105, 108, 122, 126, 229`; `Switch.swift:53, 63, 115-116, 187, 189`; `Activated.swift:78` |
| … including "No workspace N" and new workspace while building on another display | WRONG for those rows | `Send.swift:6-8, 17-19` return `[Self.noWorkspace(n)]` and `Switch.swift:188` returns `[finishBuildModeFirst]`. Both are announce effects, so the line reads `effects 1` plus `announce on`. The text is in the private part |
| The socket line keeps only the code; the message and choices are private | CONFIRMED | `CommandLogLine.swift:255, 274-276`. `EventLog.swift:34` writes only the public part to the day file |
| CodingKeys, `runtimeStateChange` and `revisionKey` would not see a field whose `==` is always true | CONFIRMED | `WorkspaceState.swift:216-219`; `RuntimeStateChange.swift:19-41` compares `persistedPart` with `==`; `ReadModel.swift:449-457` reads only modelled fields |
| The Engine's `handle` sites are 409, 416-420 and 472-473, and the dry run is 548 | CONFIRMED | `Engine.swift`. There is one more: `CommandResolver.swift:603` handles a hypothetical copy. It is harmless |
| `inout` would touch about 100 signatures; returning a tuple breaks every test call | CONFIRMED in spirit | 2,042 `.handle(` calls in 80 test files |
| 33 `refused(` sites in `CommandResolver` and 9 in `ProfileChange`; `usage` at 921, 976 and 1046, and at `ProfileChange` 149 and 163 | CONFIRMED | grep |
| "No front window" hides five causes | PARTIAL | `frontWindow(on:)` (`Send.swift:189-198`) returns nil in six ways: the display shows no workspace, no `lastFocused`, the member is missing, the window is untracked, it is left alone, or it is parked. A missing `targetDisplay` adds a seventh at `CommandResolver.swift:214`. The Issue's slugs include `front-not-at-frame`, which has no check behind it, and `front-not-shown` and `front-parked` are the same check |
| The no-op sites (149, 183, 221, 288, 440, 515, 930, 945, 1074) give `ok` with no reason | CONFIRMED, low value | The socket line already drops `changed` (`CommandLogLine.swift:252`). With the command and `acted ws/window`, most reasons can already be inferred |
| Settings-window and menu commands skip the socket | CONFIRMED | `WorkspacesPageView.swift:345-351` calls `engine.reply(to:app:"")`. Also `DisplaysPageView.swift:393-411`, `Engine+Settings.swift:121-141, 189-194` and `Engine+Menu.swift:18-35`. The events they cause still get `#n` lines; a refusal leaves nothing |
| P2-01: the engine's own refusals have only the socket line | Overstated | The socket line already prints the code publicly (`not_trusted`, `not_ready`, `revision_conflict`, `shutting_down`; `CommandLogLine.swift:255`). Only non-socket callers lose it, and P1-50 covers them |
| P2-86: no id joins a socket line to the events it caused | CONFIRMED, low value | The loop runs a request's events back to back: `Engine.swift:351` awaits `answer()` inside the serial loop, and `:552` processes each event. With Issue 01's `seq`, joining by adjacency is reliable |
| `focusWindow` is non-mutating | CONFIRMED, near-unreachable | `Activated.swift:71-80`. The resolver checks the same condition first (`Activated.swift:82-85`) |
| Blocked by 03 | Soft | A read-back sink already exists: `EventLogFile(folder:)` in `LiveCommandSocketTests.swift:200-224` and `EventLogTests.swift:24`. `note` lines parse as `other` (`e2e/src/oracles/events.ts:38-41`), and no e2e code parses socket outcome text |

**Missing from the P1-17 table.**
- `Switch.swift:170`: `switchToPrevious` with no `previous`, the common reason ⌃⌥⌘B does nothing.
- `Switch.swift:124`: the same-workspace re-assert. That is the mechanism of `bug-audit-2026-12-02/issues/05` (⌃⌥⌘B does nothing after a move or swap). Issue 10 as written would not diagnose that real bug; Issue 11's P1-132 would.

**Mechanism caveats not in the contract.**
1. **Vacuous test asserts.** With `DecisionNotes.==` always true, `#expect(state.notes == expected)` passes whatever the notes hold. Tests must compare the inner `[DecisionNote]`.
2. **Notes from shared helpers.** Rules call each other:
   - `switchTo` from `activate` (`Activated.swift:68`) and `createWorkspace` (`Switch.swift:216`);
   - `rename` from `createWorkspace` (`Switch.swift:215`);
   - `activateVariant` from relaunch (`Relaunch.swift:129`) and from a saved-arrangement apply whose effects are discarded (`SavedArrangements.swift:189`).

   A note added inside such a helper is written under an `activated`, `launched` or `applyArrangement` index. The contract should say whether notes go only at the entry rule or carry a context.
3. **Non-mutating helpers.** The reasons often sit in non-mutating helpers that the resolver calls on a `let` state:
   - `ownDisplay(of:)` (`CommandResolver.swift:87`);
   - `frontWindow(on:)` (`:214`, `:239`);
   - `zoneTarget`, `sendable`, `deleteDestination`, the private `pointerMove` (`Switch.swift:96`) and `frame(of:)`.

   These need reason-returning siblings. The claim of "no signature changes" holds for the reducers, not for these helpers.
4. **A behaviour change.** The criterion "a missing target display gives `no-target-display`, not 'No zone N'" changes the CLI reply code from `no_such_zone` to `refused` (`CommandResolver.swift:236-237`). That is a behaviour and exit-code change inside a logging Issue, for a state that is almost unreachable: `targetDisplay` is nil only with no main display (`WorkspaceState.swift:203`).

### Issue 10: debug value

**Rating: Low to Medium on its own rows; Medium as the enabler of 11, 13 and 18.** Scenarios:
1. **A CLI or agent refusal.** `koko zone 2` refused overnight. Today the file has `zone 2 -> refused rev N`. The slug would split "no front window" by cause.
   - The owner had no CLI refusals in 5 days.
   - The person or agent at the CLI got the message at the time.
   - Issue 21 already puts the message in the file's `private` field, and the messages are already distinct for every cause except "no front window".
2. **A Settings-window refusal.** "I clicked renumber or apply arrangement in Settings and nothing happened." Today nothing is written. The `settings command` line fixes it. This is rare, and the user sees red text under the control.
3. **The core switch refusals in P1-17.** Most guard states that are almost unreachable: no main display, a display gone between press and handle, a focus already checked by the resolver. The real "pressed and nothing happened" cases in the file are no-op or choice outcomes, which are in Issue 11.

### Issue 10: cost

- **Source.** About 700-900 lines in about 20 files:
  - the mechanism, about 100-150 lines;
  - `RefusalReason` with about 40 cases, the 42 refusal sites and the custom Codable and `==` on `Failure`, about 200;
  - `NoopReason` and its plumbing through `Resolved`, `CommandResolution` and `Mutation`, about 60;
  - the origin parameter and the `settings command` lines across the Engine, two SwiftUI pages and `Engine+Menu`, about 80;
  - request ids (a non-wire field on `CommandReply`, the socket line and the `req events` line), about 60;
  - the formatter for the core notes, about 60.
- **Tests.** About 70: about 40 refusal reasons, 10 no-ops, 12 reducer notes, Codable, and 5 Engine tests. About 800-1,200 lines.
- **Risk.** e2e and oracle risk is low (socket text is not parsed; `note` parses as `other`). Privacy risk is low (public slugs). The hot path costs one array clear per `handle`. Disk volume is negligible.

### Issue 10: minimal slice

- **Keep:**
  - the `DecisionNotes` field and the Engine drain exactly as contracted, plus the always-true `==` test caveat;
  - notes for the switch family's real refusals: `Switch.swift:170` (no previous, missing today), `:115` (previous or workspace gone, display shows nothing), `:53`, `:63` and `:189` (prompt open, for the double press), each naming `ws <id>#<number>`.
- **Cost.** About 150 source lines and 6-8 tests.
- **Leaves out:**
  - every `RefusalReason` except one shared `frontWindowGap(on:)`, which belongs with Issue 11's slice;
  - `NoopReason`;
  - the `settings command` line;
  - P2-01, P2-86 and the change to `focusWindow`;
  - the `no_such_zone` behaviour change.

  Issue 21's `private` field gives the text of the resolver and HUD refusals at a fraction of the cost.

## Issue 11: claims checked against the code

| Claim | Verdict | Evidence |
|---|---|---|
| Refusals return `[]`, the same line as a success | CONFIRMED | Refusals: `Variants.swift:41, 121, 132, 145`; `Cycle.swift:17, 27`; `Accordion.swift:149-153`; `MoveWorkspace.swift:10, 49-50, 87-88`; `Delete.swift:57, 59-62`; `Switch.swift:251-255`; `BuildMode.swift:46, 51, 77, 98-100`; `Zone.swift:14, 16, 34`; `Seats.swift:24, 36`; `Send.swift:37, 39, 44, 69, 73, 94-96`. Successes that also return `[]`: `Variants.swift:236, 244`; `BuildMode.swift:133-135`; `Accordion.swift:157` |
| These rows are silent | PARTIAL | Several are HUD-announced, not silent: `Reorder.swift:10, 13`; `ShowAll.swift:13`; `MoveWorkspace.swift:12`; `Zone.swift:15, 35`; `Send.swift:42, 68, 71`; the misfit lines at `Observed.swift:60-69` (P2-55). Their text is the private part that Issue 21 keeps |
| P1-133: the own-display chain | CONFIRMED | `Switch.swift:75-80, 374-376`; `WorkspaceState.swift:142-161`. `ownDisplay` is non-mutating and also used by `CommandResolver.swift:87` |
| P1-134: the focus choice | CONFIRMED | `Switch.swift:449-455`; `Send.swift:205-222`. `focusShownMember` is `mutating` |
| P1-135: `assertDesk` skips | CONFIRMED, overbuilt | The loop runs over every tracked window for each display (`Switch.swift:330`), so "skipped" lists nearly every window per display per switch. Restrict it to members of the shown workspace and to anomalies (a left-alone member, an ownerless park) |
| P1-138: `cancelNewWorkspace` | CONFIRMED | One guard with five conditions, `Switch.swift:251-255` |
| P1-158: eight reasons | PARTIAL | Six conditions in one guard plus "alone in its zone": seven (`Cycle.swift:12-17, 26-28`) |
| P2-62: the pointer move reasons | CONFIRMED | `Switch.swift:96-99`, a private non-mutating func. It is the likely answer to the real `effects 0` switches above, yet the Issue makes it `.debug`, so it reaches no file before Issue 06 |
| Overlap with 07 and 08 | Not stated as overlap | Derivable in the Engine with no core change: P1-134 from the `focus`/`activateKoko` effect plus `before.lastFocused`; P2-63, P2-71 and P1-162 from before/after diffs; the outcome halves of P1-147 and P1-148 from membership diffs |

### Issue 11: debug value

**Rating: High for the switch-family slice; Low for most other rows.** Scenarios:
1. **"⌃⌥⌘B did nothing"** (`bug-audit-2026-12-02/issues/05`). Today: `switchToPrevious shown [d:4] -> [d:4] effects 0`. P1-132 would print "same workspace: re-assert" where "no previous" would show if `previous` were missing. Diagnosable in one line.
2. **"I pressed 5 or clicked pill 5 and nothing happened."** There are 30 real lines like this in 5 days. P1-132, P1-133 and P2-62 would say focus-only, re-assert, refused or pointer not moved (off, drag, one display), and name `ws <id>#<num>`.
3. **"Workspace 4 opened on the main display, not the one I set"** (ADR-0017, the pill rule in memory). P1-133's `via preferred / parked display / main fallback` answers it, with the profile and slot in the private part.

Lower value:
- send, zone and cycle hotkeys with no front window: Medium, through the shared front-window cause;
- variants, seats, gather, accordion, templates, build mode, rename, reorder, delete and move: Low, because they are rare, mostly gated by the build-mode UI, or already announced on the HUD.

### Issue 11: cost

- **As written.** About 31 rows, about 130 slugs, notes in about 45 reducer functions, and reason siblings for about 8 non-mutating helpers. Roughly 800-1,300 source lines and 1,500-2,500 test lines (one reducer test per slug, plus Engine tests). It is several Issues' worth of work.
- **Risk.**
  - e2e risk is low: the `processed` line is untouched and `note` parses as `other`.
  - Privacy needs care where payloads carry names (variant and template names, bundle ids). Type the payloads as ids where possible.
  - Disk: about 1-4 lines per switch, about 135 switches a day, so +20-80 KB a day against day files of 200-330 KB. Fine.
  - Hot path: none, provided no note is added on `pointer` or quiet `observed` events. `assertDesk` also runs from observation re-asserts (`Observed.swift`, `DisplayChange.swift`, `Relaunch.swift`), so P1-135 notes would also be written under observation events.

### Issue 11: dependencies

- **On Issue 10.** Hard only for the `DecisionNotes` field and the Engine drain, not for `RefusalReason`, `NoopReason`, `settings command` or `req` ids. Split the dependency.
- **On Issue 06.** P1-136, P2-61 and P2-62 need Issue 06 to reach any file.

### Issue 11: minimal slice

- **Keep two pieces:**
  - **One notice-level note per switch-family event** (`switchTo`, `switchToNumber`, `switchToOwnDisplay`, `switchToPrevious`), merging P1-132, P1-133, P1-134 and P2-62: `note <n> switch ws <id>#<num> display <d> <switched|focus-only on <d2>|same: re-assert|refused: <reason>> via <shown|preferred|parked display|main fallback> focus <k via last-focused|lowest key|koko|none> pointer <moved|off|drag|one display>`. It needs `ownDisplayChoice(of:)` beside `ownDisplay(of:)`, and `pointerMove` made mutating or returning a reason.
  - **A pure `frontWindowGap(on:)`** used by `Send.swift:39`, `Zone.swift:16` and `CommandResolver.swift:214, 239`, so the hotkey's send, zone and cycle refusals and the CLI's "no front window" name the same cause.
- **Cost.** About 200-250 source lines and 20-30 tests.
- **Leaves out:**
  - the variant, seat, gather, accordion, template, build-mode, rename, reorder, delete and move rows;
  - P1-135, P1-136, P1-138;
  - every P2 row except P2-62.

  The HUD-announced ones come back with Issue 21.

## Not verified

- The two real `switchToNumber 5 … effects 0` lines are explained only by code reading. I did not reproduce them.
- The line, size and test estimates are estimates, not counts of a written change.
- Two displays: untested, as the Issues say.
- I read `state.json` once, for window and workspace counts only.
