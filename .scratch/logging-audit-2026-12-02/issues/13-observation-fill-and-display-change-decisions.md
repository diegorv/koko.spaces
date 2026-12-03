# 13: What the core decides about a window or a display change writes a note line

**Status:** needs-triage
**Blocked by:** 06, 10

**What to build:** Each decision the core makes when it reads the world (adopt, move, put back, forget or ignore a window; fill a waiting place; follow an activation; react to a display change) appends a closed note, and the Engine writes it as a `note <n> <slug> <public ids>` line at the level the row gives. The rows marked `.debug` go to the debug tier of Issue 06. The notes use the mechanism Issue 10 defines; the `processed` line stays byte-identical.

Source: logging audit 2026-12-02 ([report](../report.md), section 8, Issue 13)
Decisions: D1 (decided by the owner: the private part reaches the day file in a separate `private` field, printed only with `koko log --private`); D2 (decided by the owner: `.info`/`.debug` rows go to the `debug-*.jsonl` tier); D4 (recommended, open at triage: new prefix-free lines in `events`, the `processed` line untouched); D6 (recommended, open at triage: reasons from `DecisionNotes`)

## Problem and evidence

When an observation changes the desk, the day file holds `#<n> observed queued <q> displays same effects <k>`. It does not say why a new window joined workspace 3, why a window was put back, why a waiting place did not fill, or what a display change did. The report counts about 300 such silent sites in the core (section 6.1); this Issue covers the observation, fill, activation and display-change ones. A bare file name below is under `Sources/KokoCore/Workspace/` with the `WorkspaceState+` prefix (`Observed.swift` is `WorkspaceState+Observed.swift`), except where a folder is given.

How to read the table: the Note column is the content of one note. The Engine prints it as `note <n> <slug> <ids>`, and `<reason>` is a closed enum case, one per branch listed in Silent today. Private: frames, bundle ids and app names, titles and profile names stay in the `private` field. Level is `.notice` and the line reaches the day file (`events`) unless the row says `.debug`. Dedupe means once per window (or place, or stretch) until the value changes.

| ID | Where | Silent today | Note | Level, volume |
|---|---|---|---|---|
| P1-10 | `Activated.swift:34-70`, `:137-162` | `activated` names no pid or window and not the branch taken: the window is focused, a sibling is focused instead of switching, a left-alone window is refused, the window is brought into build mode, a workspace is switched on a display, or the focus is cleared (untracked window, no owner, owner shown) | `activation <n> pid <p> window <k/none> -> <focused/sibling <k>/refused: left-alone previous/brought into build/switched ws <id> display <d>/cleared: untracked/no owner/owner shown>`; a switch with no target display is `.error` | notice, about 400 a day |
| P1-118 | `Observed.swift:56-59`, `:142`; `DisplayChange.swift:50-52`; `DisplayAssignment.swift:26` | A whole observation is ignored: session locked, no displays, no main display | `observation <n> ignored: <locked/no displays/no main display>`; dedupe: once on entering and once on leaving | notice, rare |
| P1-120 | `AppRules.swift:9-13`, `:89-120` | Whether an app rule applied, which display its switch used, or why it did not (not the normal view, a prompt open, no workspace of that number, already shown) | `app rule window <k> -> ws <id> via <shown/preferred/target>` / `app rule skipped: <not normal view/prompt open/no workspace <num>/already shown>`, only when a rule exists; the bundle id is private | notice, per ruled window |
| P1-122 | `Observed.swift:353-360`, `:449-454`, `:691-694`; `Membership.swift:119-141` | A window that crossed to another display is adopted, put back, kept hidden during show all, or ignored | `cross window <k> to display <d> -> <moved ws <a>-><b>/stayed ws <id>/put back/ignored: <reason>>` | notice, per crossing |
| P1-123 | `Observed.swift:378-382`, `:471-487` | `putBack` done or refused; the HUD text is private | `put back window <k> to display <d>` / `put back refused: <reason>`; refusals once per window | notice, rare |
| P1-124 | `Observed.swift:375`; `Handle.swift:73-79` | Work is deferred while the mouse is down, displays are unsettled or a desk re-assert is pending | `observation <n> deferred: <mouse down/displays unsettled/reassert pending>`, once per stretch | notice, per drag |
| P1-125 | `Observed.swift:656-695`, `:709-717` | A moved window's placement follows it, or silently does not (left alone, not settled, button down, dragged, relaunch, show all, hidden workspace, zoned); a shown frame on no display is ignored; a crossing is suppressed while unsettled | `window <k> moved: placement <updated free/kept zone/ignored: <reason>>`; the intended reasons (zoned, show all, hidden workspace) are `.debug` | notice for lost moves, `.debug` for intended ones |
| P1-126 | `Observed.swift:227-255`, `:332-342` | A native-tab swap (a window id replaced by another) is accepted or rejected | `tab swap window <k> -> cg <wid> <accepted/rejected: <reason>>`; a plain close stays silent | notice, rare |
| P1-127 (rescue half) | `Relaunch.swift:210-238` (`rescue`), called from `Handle.swift:79` while running and `:320` at launch | A rescue brings off-display windows back through ordinary restore effects (or a seat), so the `processed` line and Issue 08's before-and-after diff cannot tell its restores from any other | `rescue <n> windows [<k> …]`, one note per pass that moved a window, written where `rescue` appends its effects. The windows it skips are P1-24 in Issue 12; the left-alone and comeback half of P1-127 is Issue 08's | notice, rare |
| P1-128 | `Observed.swift:423-427`, `:640-648` | A parked window found on screen and its re-park | `escaped window <k> re-parked`, with a consecutive count so a loop is visible | notice, rare |
| P1-129 | `Observed.swift:205`; `Sources/KokoCore/Eligibility/Eligibility.swift:30-62` | Whether a new window is managed, and why not | `window pid <p> cg <wid> eligibility <managed/minimized/settled/role/subrole/layer/small/not settable>`, on change only | notice for a refusal, `.debug` for managed; once per new window |
| P1-140 | `Sources/KokoCore/Parking/ParkingGeometry.swift:24-44`, `:56-75`; `Switch.swift:374-390` | The park corner, the `?? .bottomRight` fallback when every corner is reached, the Zoom exception | `park window <k> display <d> corner <c> fallback <y/n>` | `.debug`; the fallback at notice; per park |
| P1-141 | `Fill.swift:20-24`, `:41-63`, `:115-125`; `Sources/KokoCore/Workspace/RestoreBursts.swift:103-111` | Fill gates: a process excluded from bursts (re-matched at launch, or its first window came after the start limit); a candidate dropped for no bundle id, left alone, torn-off tab, burst closed, or no waiting place of its app from another process; places not offered (provisional, no end of validity, expired); desk not normal | `fill <n> skipped: <view/prompt/no main>`; per-candidate and per-place reasons at `.debug`, counts at notice | notice for gates and counts, `.debug` for reasons; after a relaunch |
| P1-142 | `Fill.swift:128-149` | Which window filled which place (greedy pairing) | `fill window <k> -> place <m> ws <id> by <frame/size/title/order>`; the app name is private | notice, rare |
| P1-143 | `Fill.swift:150-176`, `:194-221` | A pair skipped for a gone workspace (the place is kept); a stray's display picked with a main fallback | `fill skipped place <m>: ws gone`; `fill stray window <k> display <d> via <place/seat/zone/main fallback>` | notice, rare |
| P1-144 | `Fill.swift:242-284` | Six refusals for a returned place: not waiting, expired, workspace gone, joined window untracked or no longer a member, size or arrival gap does not fit, no candidate | `returned place <m> refused: <reason>` | notice, rare |
| P1-156 | `WaitingPlaces.swift:11`, `:39-45` | `capturePlace` and `release` decisions | `place <m> <captured/released> window <k>` | `.debug`, per close |
| P1-157 | `SavedArrangements.swift:84-91`, `:115-190`; `Sources/KokoCore/Command/CommandResolver.swift:986-1010`; `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift:783-806` | The restore on a display change: no profile, nothing saved, aborted with no main display, per-display choice, skipped workspaces or variants, placements that fall back to main | `arrangement <n> restore <no profile/none saved/aborted: no main/restored ws <r> skipped <s>>`; per display `display <d> slot <i> shows <a> want <b> -> <set/swap/kept: <reason>>` | notice, rare |
| P1-164 | `Sources/KokoCore/Displays/SlotRule.swift:45-102` | Display classification: first match by UUID or name, a name that arrives late, duplicates | `display <d> classified <built-in/rule <i> by <uuid/name>/unclassified: <reason>>`, on change; names private | notice, rare |
| P2-64 | `Activated.swift:93-101` | `lastFocused` is not touched for a non-member | trace | `.debug`, rare |
| P2-65 | `Relaunch.swift:122-130` | Variants are reset to 0 at relaunch | `relaunch variants reset ws [..]` | notice, once per run |
| P2-66 | `Relaunch.swift:131-156` | A display that changed size has its windows restored | `relaunch display <d> size changed: restored <n>` | notice, once per run |
| P2-67 | `Relaunch.swift:139-149` | A filled stray of a hidden workspace is parked | `relaunch stray window <k> parked` | notice, once per run |
| P2-68 | `Sources/KokoCore/Workspace/RestoreBursts.swift:86-147`; `Fill.swift:44-83` | Burst lifecycle: start, extend, close, prune | `burst pid <p> <started/extended/closed> windows <n>` | notice, per relaunch |
| P2-73 | `DisplayChange.swift:83-136`, `:185-191` | Frame mapping on a display change | per window trace; one summary line | per window `.debug`, summary notice |
| P2-74 | `DisplayChange.swift:168-178` | Placement repair | `placement repaired ws <id> member <m>` | notice, rare |
| P2-75 | `DisplayChange.swift:204-212` | The re-assert on new displays ends show all or adds a focus | `reassert on new displays: <ended showAll/focus>` | notice, rare |
| P2-76 | `DisplayAssignment.swift:29-112` | Pick tiers, returning cleanup, preferred slots | fields on the `display <d> gets ws <id> via ...` line of P1-153 (Issue 08) | notice, rare |
| P2-77 | `MoveWorkspace.swift:51-96` | Move and swap success | `move workspace <id> <a> -> <b> filler <id/minted>` | notice, rare |
| P2-78 | `Delete.swift:80-98` | Delete's re-assert branch | a field on the delete line of P1-154 (Issue 11) | notice, rare |
| P2-80 | `WaitingPlaces.swift:74-91` | Place removals and the placement forgets | `place <m> removed by <reason>` | notice, per close |
| P2-82 | `Sources/KokoCore/Workspace/Arrangement.swift:69-98` | `replaceZones` drops stale zone ids and seats | `zones replaced ws <id> stale <s> seats dropped <d>` | notice, per template |
| P2-83 | `Sources/KokoCore/Workspace/Workspace.swift:75-117` | `recall` drops placements whose zone is gone | `member <m> recalled ws <id> dropped <d>` | notice, rare |
| P2-84 | `Accordion.swift:25-141` | Accordion relayout skipped or restored | `accordion ws <id> zone <z> stack <k> restored <r>`, when r is above 0 | notice, per window open |
| P2-85 | `Sources/KokoCore/Workspace/Frame.swift:29-44` | Inset clamps | `bar inset clamped display <d>` | notice, rare |
| P2-89 | `Sources/KokoCore/Displays/DisplayID.swift:28-36`; `SlotRule.swift:60-62`; `Sources/KokoPlatform/Displays/LiveDisplayProvider.swift:45` | Two identical displays at one origin share an id | `displays share id <d>` | `.error`, rare |

P2-76 and P2-78 add fields to lines that other Issues write (P1-153 is in Issue 08, P1-154 in Issue 11). Section 8 does not make those Issues blockers here; if the line does not exist yet when this Issue starts, the field waits for it.

Two displays. The owner has not hand-tested more than one display for most of these behaviors, and no real two-screen trace of any line exists. The E2E line names displays-01, the live scenario for two screens; its sign-off run is what shows these lines with two displays.
- Untested on two displays: P1-10 (the `switched ws <id> display <d>` branch; manual check 9, a real ⌘Tab, has no two-display record), P1-118 (no main display), P1-120, P1-122, P1-123, P1-124, P1-125, P1-128, P1-140, P1-143, P1-157, P1-164, P2-66, P2-73 to P2-78, P2-85, P2-89 (needs two displays).
- Independent of the display count: P1-126, P1-129, P1-141, P1-142, P1-144, P1-156, P2-64, P2-65, P2-67, P2-68, P2-80, P2-82 to P2-84.

## Acceptance criteria

- [ ] Each row above writes its line at the level the table gives, with the closed slug of the branch that fired. Public text holds ids, keys, pids, window ids, counts and slugs; names, bundle ids, frames and titles are in the `private` field only.
- [ ] Repeating lines are written once until the value changes: P1-118, P1-123 (refusals), P1-124, P1-128, P1-129, P1-164.
- [ ] `.debug` rows (P1-125 intended reasons, P1-140 non-fallback, P1-141 reasons, P1-156, P2-64, P2-73 per window) reach the debug tier and not `events`.
- [ ] The `processed` line is byte-identical. No new line starts with `#<digits> `, `hotkey `, `url `, `announce on` or `dropped park of window`. The oracle fixture test shows each new line parses as `other`.
- [ ] Notes never reach state.json and never bump the revision.
- [ ] Tests, written first and seen failing: reducer notes per branch (one test per slug, asserting `state.notes`); Engine tests that read each line back through the recording sink of Issue 03.
E2E: quick, day-03, displays-01

## Comments

- 2026-12-02: Filed from the logging audit at 62443f28. Line numbers are at that commit. Not reproduced live.
- 2026-12-02: Re-checked at 62443f28: `Sources/` is unchanged since the audit's 1af3eea8 and every cited range exists. The reason lists per row come from the audit's work files (`core-observed.md`, `core-fill-activated-relaunch.md`, `core-waiting-displays-invariants.md`, `core-arrangements-membership-misc.md`) and were not compared guard by guard with the code. The audit did not open several `co` and `cfar` sub-items (report section 9).
- 2026-12-02: Moved to the MVP cut ([ranking](../work/mvp-ranking/ranking.md)):
  - to Issue 24: the Engine-side rows P2-68, P1-118 and P1-124;
  - to Issue 23: the first half of P1-10, the pid and the window.

  Still here: P1-10's branch reasons and every row that needs a core note.
- 2026-12-02: One part of P2-68 comes back here from Issue 24: the timed close, a burst that closes by time while its process keeps running (`burst pid <p> closed`). The Engine reads only `restoreBursts.startedAt` and cannot see that close without copying the core's `isRestoreBurstOpen`, so it is a core note owned by this Issue. Issue 24 writes `closed` only when the process ended. Decided at Issue 24's fix step; the owner confirms or overrules it (then the Engine computes the close in Issue 24's follow-up).
