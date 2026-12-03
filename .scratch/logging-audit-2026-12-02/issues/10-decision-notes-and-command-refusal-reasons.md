# 10: A refused or no-op command, and a refused switch or focus inside the core, says why in the log

**Status:** wontfix
**Blocked by:** 03

**What to build:** Add `DecisionNotes`, a transient list on `WorkspaceState` where a core rule records why it refused or what it chose, which the Engine writes out after each `handle`. Give every `CommandResolver` refusal and no-op a closed reason that the socket line prints, off the wire. Write a `settings command` line for commands that come from the Settings window or the status menu, and use the new notes for the switch, focus, new-workspace and switch-by-number refusals that read as `effects 0`. Issues 11, 13 and 18 add their notes on top of this mechanism.

Source: logging audit 2026-12-02 ([report](../report.md), section 8, Issue 10)
Decisions: D1 decided by the owner (names go to the private part, which reaches the file in the `private` field); D4 recommended, open at triage (new prefix-free lines in `events`); D6 recommended, open at triage (reason enums on replies, then the transient `DecisionNotes` field, in that order)

## Problem and evidence

KokoCore cannot log (ADR-0002, and the lint of ADR-0006). The core's refusals return `[]` and read in the day file as `effects 0`, indistinguishable from a dropped event. The command layer loses its reason too: the socket line keeps only the code, because the message and choices are private (`Sources/KokoPlatform/CommandSocket/CommandLogLine.swift:247-277`, section 6.1 and 6.2).

### The `DecisionNotes` mechanism (report section 6.2, layers 2 and 3)

Contract, which Issues 11, 13 and 18 rely on:
- `DecisionNotes` is a struct holding `[DecisionNote]`. `WorkspaceState` has one as `package var notes`.
- Its `==` always returns true. State equality, `runtimeStateChange` (`Sources/KokoCore/RuntimeState/RuntimeStateChange.swift:19-41`) and every existing test see no difference.
- It is not in `WorkspaceState.CodingKeys` (`Sources/KokoCore/Workspace/WorkspaceState.swift:216-219`), so it is never written to `state.json`, and a decoded state starts with none.
- It is not read by `ReadModel.revisionKey(of:)` (`Sources/KokoCore/ReadModel/ReadModel.swift:449`), so a note never moves the revision.
- `handle(_:acceptedFreePlacement:)` empties it first (`Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:25-26`). A rule appends a note where it refuses or chooses, for example `notes.add(.refused(.switchToNumber, .noWorkspace(4)))`.
- The Engine drains it after every `handle` it runs for real and writes one `events` line per note, at `.notice`: `note <n> <slug> <public ids>`, with names in the private part. `<n>` is the index of the Engine step. It drains after each of the `handle` calls in `Engine.process`: the landed parks (`Engine.swift:409`), the event itself (`:416-420`) and the rule and profile events after a renumber (`:472-473`). It drains nothing from the copy a dry run handles (`Engine.swift:548`).
- `DecisionNote` is a closed enum. Each case has a slug, so a slug is a compile-checked value and a test can assert why a rule refused with `state.notes`.
- KokoCore imports no `os`. Only the Engine writes lines.

The alternatives the report weighed are an `inout DecisionNotes` parameter, which touches about 100 private signatures in the `apply` tree, and returning `(effects, notes)`, which breaks every `handle` call in the tests. The report recommends the field.

### Refusals and no-ops of commands

| Row | Where | Silent today | Proposed line | Volume |
|---|---|---|---|---|
| P1-48 | `CommandResolver.swift`: about 33 `refused(` sites (for example `:103, 213-216, 236-241, 485, 512, 1096, 1106`) and the `usage` failures at `:921, 976, 1046`; `ProfileChange.swift:52-119` (9 sites) and `:149, 163` | every refusal is public `refused` or `usage`; the reason is in the private message; "no front window" hides five causes | a closed `RefusalReason` slug on `CommandReply.Failure`, off the wire: `-> refused reason <slug> rev N` | per refusal |
| P1-49 | `CommandResolver.swift:149, 183, 221, 288, 440, 515, 930, 945, 1074` | a no-op success is `ok rev N` with no reason and no Engine line | a closed `NoopReason` on `CommandReply.Mutation`, off the wire: `-> ok noop <slug> rev N` | rare |
| P1-50 | `Engine+Command.swift:36-37`; `Engine+Settings.swift:121-128, 134-141, 149-194`; `Engine+Menu.swift:18-35`; `WorkspacesPageView.swift:345-361`; `DisplaysPageView.swift:393-412`; `SettingsWindowModel.swift:183-195, 567-584` | Settings-window and status-menu commands skip the socket, so their refusals and outcomes are written nowhere | `settings command <kind> from <control/menu> -> <ok/refused <slug>>`, written in `commandReply` and in the profile and arrangement entry points. `ok noop <slug>` for a no-op | per click |
| P2-01 | `Engine.swift:529-564` | the engine's own refusals (`not_trusted`, `not_ready`, `revision_conflict`, `shutting_down`) have only the socket line | `req <id> refused by engine: <code>` | rare |
| P2-86 | Engine `answer`; socket `handled` | no id joins a socket line and the events it caused | the Engine numbers the requests it answers; the socket line gets `req <id>`, and the Engine writes `req <id> events <n> <m>` with the indexes of the events the request ran (none for a dry run) | per command |

Starting set of reasons, from the slice note (`work/core-command-resolver.md`, gap 01, 03, 04, 12, 20); the enum is closed and names may change in review. Refusals: `show-all-on`, `build-mode-on`, `name-prompt-open`, `shown-on-other-display`, `not-shown-on-any-display`, `needs-number`, `no-target-display`, `no-window-on-display`, `front-not-shown`, `front-parked`, `front-not-at-frame`, `front-left-alone`, `window-not-shown`, `window-left-alone`, `blank-name`, `number-out-of-range`, `delete-into-self`, `keeps-one-per-display`, `only-hidden-workspace-reserved`, `variant-limit`, `keeps-one-variant`, `variant-name-taken`, `variant-has-no-layout-for-configuration`, `zone-out-of-range`, `gather-needs-shown`, `template-exists`, `builtin-template`, `no-zones-to-save`, `blank-bundle-id`, `no-active-profile`, `desk-empty`, `combination-differs`, `workspace-has-no-number`, `profile-name-blank`, `profile-exists`, `slot-name-invalid`, `rule-needs-match`, `bad-uuid`, `rule-exists`, `profile-changed-while-open`. No-ops: `already-shown-there`, `already-own-workspace`, `already-numbered`, `show-all-already-on`, `show-all-already-off`, `preference-unchanged`, `profile-unchanged`, `uuid-already-present`, `rule-unchanged`, `no-such-rule`.

Reply plumbing: `EngineRefusal.refused(code:message:choices:)` (`Engine+Command.swift:37, 80-`) carries the reason through to the reply. `CommandReply.Failure` is `Codable`; its reason is not in its coding keys, a decoded failure has none, and `==` ignores it, so a reply that went over the wire still equals the one built. The same holds for the no-op reason and the request id.

### Refusals inside the core (P1-17)

Each of these returns `[]` today and is noted through `DecisionNotes` as `note <n> refused <kind> <reason> [ids]`, which folds the report's `refused <n> <kind>: <reason>` into the uniform `note` shape. Volume: per refused press.

| Where | Refusal | Reason |
|---|---|---|
| `WorkspaceState+Switch.swift:53` | a shown workspace, no target display | `noTargetDisplay` |
| `WorkspaceState+Switch.swift:63` | a hidden workspace with no own display, or whose own display shows nothing | `noOwnDisplay` |
| `WorkspaceState+Switch.swift:115` | the display shows nothing, or the workspace is unknown | `displayShowsNothing`, `noSuchWorkspace` |
| `WorkspaceState+Handle.swift:98, 102, 122, 126` | `switchTo`, `switchToNumber`, `focusDisplay`, `createWorkspace` on a display that is gone, or none named and no main display | `displayNotConnected`, `noTargetDisplay` |
| `WorkspaceState+Handle.swift:105, 108` | `switchToOwnDisplay` of an unknown id; `switchToPrevious` with no target display | `noSuchWorkspace`, `noTargetDisplay` |
| `WorkspaceState+Handle.swift:228-229` | `delete` with no display to act on | `noTargetDisplay` |
| `WorkspaceState+Send.swift:6-8, 17-19` | a number with no workspace (the HUD says "No workspace N") | `noSuchWorkspace`, with the number |
| `WorkspaceState+Activated.swift:78` | `focusWindow` of an untracked, left-alone or not shown window | `windowUntracked`, `windowLeftAlone`, `windowNotShown` |
| `WorkspaceState+Switch.swift:186-189` | `newWorkspace` with no target display, a display that shows nothing, a build on another display, or a name prompt open | `noTargetDisplay`, `displayShowsNothing`, `buildOnAnotherDisplay`, `namePromptOpen` |

`focusWindow` is a non-mutating `func` on purpose (`WorkspaceState+Activated.swift:71-77`: "it changes no state"). Recording a note makes it `mutating`, or the note moves to its caller in `apply`; either way that comment must be updated.

## Acceptance criteria

- [ ] `DecisionNotes` and `DecisionNote` exist as in the contract above. `state.notes` is empty after a `handle` that refuses nothing, and holds the note after one that refuses.
- [ ] Two states that differ only in their notes are equal, have the same `revisionKey`, and give `RuntimeStateChange.none`.
- [ ] Encoding a state that holds notes gives the same bytes as encoding it without them, and decoding gives a state with no notes.
- [ ] The Engine writes one `note <n> <slug> <public ids>` line per note after each real `handle` in `process`, with names only in the private part, and writes none for a dry run.
- [ ] Every `refused` and `usage` failure that `CommandResolver` and `ProfileChange` build carries a closed reason. The socket line reads `-> refused reason <slug> rev N`, and `-> usage reason <slug>` for a usage failure.
- [ ] Every no-op success in the table carries a `NoopReason`. The socket line reads `-> ok noop <slug> rev N`.
- [ ] The "no front window" refusal of `send` and `zone` names which of its causes applies, and a missing target display gives `no-target-display`, not "No zone N".
- [ ] A command from a Settings control or the status menu writes `settings command <kind> from <control/menu> -> <outcome>`, with `<kind>` the wire name of the command or `profile`, `prefer`, `arrangement`. A command from the socket writes no `settings command` line.
- [ ] The engine's refusals write `req <id> refused by engine: <code>`; a successful real command writes `req <id> events <n> <m>`; the socket line of both carries `req <id>`.
- [ ] Each core refusal in the table writes its note, and no refusal writes a note for an event that did refuse nothing.
- [ ] The wire format and the `processed` line are unchanged. A reply with a reason, a no-op reason or a request id encodes to the same bytes as one without. No new line starts with `#<digits> `, `hotkey `, `url `, `announce on` or `dropped park of window`.
- [ ] Tests, written first and seen failing:
  - one resolver test per refusal reason, which asserts the reason and replaces a message-text assert where one exists;
  - one resolver test per no-op reason;
  - one reducer test per core refusal reason, asserting `state.notes`;
  - a Codable test that notes never reach `state.json`, that `==` and `revisionKey` ignore them, and that a reason, a no-op reason and a request id never reach the wire;
  - Engine tests with the recording sink (Issue 03): a socket refusal, a Settings-window refusal, a menu command, an engine refusal and a request that runs two events.

E2E: quick, presets-02

## Comments

- 2026-12-02: Filed from the logging audit at 62443f28. Line numbers are at that commit. Not reproduced live. The `refused(` count is 33 sites in `CommandResolver.swift` and 9 in `ProfileChange.swift`, which the report rounds to about 45 with the `usage` failures.
- 2026-12-02: Choices of this Issue where the report is silent: the `note <n> refused <kind> <reason>` shape for P1-17, the `req <id>` numbering for P2-86 (the report says only "`req <id>` on both"), and `req <id>` in the P2-01 line. The report's row for P2-01 reads `request refused by engine: <code>`.
- 2026-12-02: `P1-139` (the profile choice outcome) is in Issue 08, not here, though section 6.2 lists it under layer 2.
- 2026-12-03: Closed as `wontfix` on the owner's choice, after the review of the remaining Issues against the code at b5214e59 ([review](../work/review-2026-12-03/review.md)). Issue 22 writes the text of every CLI refusal and HUD announcement in the private part, and Issue 01 gave each record a `seq`, so the refusal and no-op enums, the `settings command` line and `req <id>` would repeat what the file holds. Moved to Issue 11: ⌃⌥⌘B with no previous told apart from a previous that is already shown, and why a send or zone hotkey did nothing. Moved to Issue 30, as a design option: the `DecisionNotes` contract and its three pitfalls. The CLI's `no front window` text stays: the spec and the tests fix it.
