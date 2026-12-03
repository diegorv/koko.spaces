# 08: The Engine writes what an event changed in membership, profiles, rules, displays and focus, by comparing the state before and after

**Status:** wontfix
**Blocked by:** 03

**What to build:** In `Engine.process`, which holds `before` and `state`, compare the parts of the state a bug report needs and write one line for each change: windows joining and leaving, waiting places settling or expiring, workspace renumbering, profile and saved-arrangement changes, display changes, focus display changes and left-alone flips. Ids go in the public part and names in the private part. No core change except two pure return values: `ProfileChoice` gets an outcome and `appRulesFromDesk` reports what it skipped.

Source: logging audit 2026-12-02 ([report](../report.md), section 8, Issue 08)
Decisions: D1 decided by the owner (private parts go to the `private` field of the record); D2 decided by the owner (the `.debug` line goes to the debug tier, Issue 06); D4 recommended, open at triage (new prefix-free lines in `events`); D6 recommended, open at triage (Engine diffs first, then reason enums, then decision notes)

## Problem and evidence

These changes happen inside `state.handle` and leave only `effects <k>` in the day file. Layer 1 of section 6.2 covers *what* changed with no core change: `Engine.process` already holds `before` and `state` (`Sources/KokoPlatform/Engine/Engine.swift:416-433`). The cost is one comparison of a few dictionaries per event, skipped for `pointer` events other than `up`. A diff cannot say *why*; the reasons are Issues 10, 11 and 13.

Every line is category `events`, level `.notice` unless the row says otherwise, and reaches the day file. None starts with `#<digits> `, `hotkey `, `url `, `announce on` or `dropped park of window`, and the `processed` line is untouched (section 6.3).

| Row | Where | Silent today | Proposed line | Volume |
|---|---|---|---|---|
| P1-51 | `ProfileChange.swift:57-64, 93-125`; `WorkspaceState+Handle.swift:150-181`; `Displays/SavedArrangement.swift:43-69` | removing a profile deletes its saved arrangements and may clear the active profile; a slot rename re-keys and can overwrite an arrangement | `profiles <n> -> <m> active <set/cleared/same> arrangements <a> -> <b> rekeyed <r> overwritten <o>`; `.error` when `overwritten` is above 0; profile and slot names private | rare |
| P1-52 | `CommandResolver.swift:972-985`; `WorkspaceState+SavedArrangements.swift:31-63`; `WorkspaceState+AppRules.swift:30-48` | a save rewrites the app rules from the desk; the counts and skipped apps live only in private messages | `arrangement saved ws <w> placements <p> replaced <y/n>; app rules <a> -> <b> added <x> changed <y> skipped ambiguous <m> unnumbered <u>`. `appRulesFromDesk` returns its skip counts beside the rules | rare |
| P1-53 | `Engine.swift:466-476`; `Engine+Settings.swift:222-236`; `AppRule.swift:60-79`; `CommandResolver.swift:435-441, 487-502` | reorder, renumber and delete rewrite or drop app rules and preferred displays; the swap partner is unnamed | `renumber ws <id> <old>-><new> partner <id> <new>-><old>; app rules <a>-><b> dropped <d>; preferences changed <p>` | rare |
| P1-119 | `WorkspaceState+Observed.swift:186-214, 386-416`; `WorkspaceState+Membership.swift:10, 25-33, 66-69` | a new window's workspace, member and binding are never recorded | `window <k> joined ws <id> member <m> display <d> pid <p> cg <wid>`. The `via <opened/rule/seat/fill/giveBack>` part and the `not tracked: <reason>` line need a core reason and belong to Issue 13 (P1-129) | per new window |
| P1-121 | `WorkspaceState+Observed.swift:159-169, 345-347`; `WorkspaceState+WaitingPlaces.swift:106-132` | a window that goes leaves a waiting place or is forgotten | `window <k> gone -> waiting place ws <id>` or `window <k> gone -> forgotten`. The `<reason>` of a forgotten window needs a core note (Issue 13) | per closed window |
| P1-127 | `WorkspaceState+Observed.swift:147, 364, 636` | left-alone flips and comebacks | `window <k> left alone` and `window <k> back`, from the `isLeftAlone` flag before and after; bundle id private. The `rescue <n> windows [..]` half of the row cannot be read from a diff and is not in this Issue | rare |
| P1-130 | `WorkspaceState+Observed.swift:134-145, 272, 287-293, 368-369`; `WorkspaceState+DisplayChange.swift:51-61, 139-180` | what the core made of a display change: configuration, arrangement picked per workspace, settled flags | `display change <n>: displays <a> -> <b> configuration <id> arrangement <reused/new> per ws`, `reused` when the workspace already held an arrangement for the new configuration; `isDeskReassertPending` before and after when it changed | rare |
| P1-137 | `WorkspaceState+Observed.swift:348-351, 808-816`; every `focusedDisplay` write | the display the hotkeys act on changes with no record | `focus display <a> -> <b> by <click/activation/frontmost>`, `click` for a `pointer` event, `activation` for `activated`, `frontmost` for `observed`, the event kind for any other | per change |
| P1-139 | `WorkspaceState+ProfileChoice.swift:11-26`; `Displays/DisplayProfile.swift:63-71`; `Engine.swift:493-501` | none, ambiguous and unchanged are one nil; a change is HUD-only; the Engine then rewrites `settings.activeProfile` | `profile <kept/changed <a>-><b>/none matched/ambiguous <k>> displays <n>`, profile indexes public and names private. `DisplayProfile.chosen(by:among:)` is rebuilt over a pure outcome (`kept`, `changed`, `noneMatched`, `ambiguous(count)`) that the Engine also calls | rare |
| P1-152 | `WorkspaceState+WaitingPlaces.swift:155-171` | provisional places settled or expired and dropped | `place <m> settled ws <id>` when a provisional place became waiting; `place <m> expired ws <id>` when a place went and its member is a member of no workspace | per close |
| P1-153 | `WorkspaceState+DisplayAssignment.swift:32-48` | a returning workspace taken back, or replaced by a filler or a minted one | `display <d> gets ws <id> via <returning/previous/filler/minted>`, from `desk.shown` before and after against `desk.returning`, `desk.previous` and the workspace list | rare |
| P2-59 | `WorkspaceState+Handle.swift:38`; `WorkspaceState+Switch.swift:136-142`; `WorkspaceState+ShowAll.swift:11-43` | show all or build mode ended by a switch, send or display action | `mode <showAll/build> ended by <kind>`, from `desk.view` before and after | rare |
| P2-60 | `WorkspaceState+Switch.swift:125-127, 170-193`; `Workspace/Desk.swift` | `previous`, `held` and `returning` per display | `desk memory display <d> previous <id> held <id>`, `.debug` (debug tier, Issue 06) | per switch |
| P2-72 | `WorkspaceState+DisplayChange.swift:63-81` | a lost display's workspace is kept as `returning` and `held` is dropped | `display lost <d>: ws <id> returning` | rare |
| P2-81 | `WorkspaceState+Membership.swift:44-58, 99, 153-163` | `forgetWindow` | `window <k> forgotten member <m> ws <id>` | per close |

The `launched` event goes from an empty state to the desk, so a diff there would call every restored window a join. For `launched` this Issue writes the profile line only; the launch summary is Issue 12.

## Acceptance criteria

- [ ] Each change in the table writes its line once for the event that made it. An event that changes none of them writes none of them.
- [ ] Ids, counts and indexes are in the public part. Workspace, profile and slot names and bundle ids are in the private part, never the public one.
- [ ] The comparison is not made for `pointer` events other than `up`.
- [ ] `DisplayProfile.chosen(by:among:)` returns what it returned before for every input, and the new outcome tells `kept`, `changed`, `none matched` and `ambiguous <k>` apart. `appRulesFromDesk` returns the same rules as before.
- [ ] The `profile` line is written for `observed` events that change the displays and for `displayProfilesChanged`, including the launch's.
- [ ] No new line starts with `#<digits> `, `hotkey `, `url `, `announce on` or `dropped park of window`, and the `processed` line is byte-identical.
- [ ] Tests, written first and seen failing, each an Engine test that drives the change and reads the recording sink (Issue 03):
  - a profile removed with saved arrangements (`.notice`), and a slot rename that overwrites an arrangement (`.error`, names only in the private part);
  - an arrangement save with a rule skipped for two workspaces and one for an unnumbered workspace;
  - a renumber that swaps two workspaces with rules and a preferred display;
  - a window opening, a window closing into a waiting place and one forgotten, and a place that settles and one that expires;
  - a window minimized and brought back;
  - a display unplugged and replugged, with an arrangement reused and one new;
  - a focus display change by a click, by an activation and by an observation;
  - each of the four profile outcomes;
  - a returning workspace, a previous one, a filler and a minted one taking a display;
  - show all ended by a switch;
  - the same events with no change, which write no line.
- [ ] A unit test for each pure part: the profile outcome, and the skip counts of `appRulesFromDesk`.

E2E: quick, displays-01

## Comments

- 2026-12-02: Filed from the logging audit at 62443f28. Line numbers are at that commit. Not reproduced live. `Observed.swift`, `Membership.swift` and the other bare names in the report are the `WorkspaceState+...` files under `Sources/KokoCore/Workspace/`.
- 2026-12-02: Dropped from P1-127: the `rescue <n> windows [..]` line. A rescue moves windows through ordinary restore effects, which a before and after comparison cannot tell from other restores. It needs a core note, so it moved to Issue 13.
- 2026-12-02: The `via` and `not tracked` parts of P1-119, and the reason of P1-121, are left to Issue 13 for the same reason: a diff cannot say why.
- 2026-12-02: P1-119, P1-121, P1-127, P1-137 and P1-152 moved to Issue 24, the MVP cut ([ranking](../work/mvp-ranking/ranking.md)), with corrections verified in the code:
  - a mouse-down sets `focusedDisplay` (`WorkspaceState+Pointer.swift:13-16`), so P1-137 compares on pointer down too;
  - the diff runs after the renumber re-handle (`Engine.swift:466-476`) and before the quit branch;
  - every line carries the event index;
  - a window that changes workspace gets a line.

  P1-130, P1-153, P2-72 and the profile-change part of P1-139 moved to Issue 24 too.

  Still here: P1-51, P1-52, P1-53, P1-139's outcome enum, P2-59, P2-60 and P2-81.
- 2026-12-03: Moved to Issue 27, as before-and-after lines of the Engine's diff: what P1-51 and P1-53 change in saved arrangements and the profile list, and P2-59's view and build display (without naming the event that ended a mode; the line's index names it). Still here: P1-52's skip counts, P1-53's swap partner, P1-139's outcome enum, P2-60 and P2-81.
- 2026-12-03: Closed as `wontfix` on the owner's choice, after the review of the remaining Issues against the code at b5214e59 ([review](../work/review-2026-12-03/review.md)). Issues 24 and 27 write the diff lines. What was left adds detail no bug asked for, and each item needs a core change: P1-52's skip counts (a skipped app is missing from the `app rules a -> b` line), P1-53's swap partner (a swap writes two `ws <id> number` lines under one index), P1-139's outcome enum (no `profile` line after a display change already means kept) and P2-60's desk memory at debug. P2-81's forgets at launch moved to Issue 12, since the launch writes no window line. If a profile-choice bug shows up, file a one-row Issue then.
