# 27: The day file records changes to variants, saved arrangements, profiles and the desk view, and what state.json and settings.json load and write

**Status:** ready-for-agent
**Blocked by:** none

**What to build:**
- **The rest of the state diff.** `EventChangeLines` also compares workspaces, their variants, the saved arrangements, the display profile list, the desk view and the build display, before and after each event, and writes one line for each change. No core change: the Engine already holds both states.
- **What the files load.** At launch, one line says what state.json held, or that it was missing. One line says what settings.json held, or that it was created from the defaults.
- **What settings.json writes.** After each successful save, one line names the fields written.
- **Writes that do not happen.** When the variant mirror keeps koko from writing state.json or settings.json, one line says so. Today the rest of the run then writes neither file, and nothing says so.

Source: the owner's question on 2026-12-03, whether the day file has every state change and what is saved in koko's JSON files. Built from logging audit Issues 08 (what is left of P1-51, P1-52, P1-53 and P2-59, as a diff), 14 (P1-29, P1-30, P2-15 and P2-44, cut) and 07 (the variant part of P2-23). Reviews: [validate-07-08](../work/mvp-ranking/validate-07-08.md), [validate-12-13-14](../work/mvp-ranking/validate-12-13-14.md) (Issue 14, minimal slice).
Decisions: D4, recommended and taken at triage: new lines with no oracle prefix. D1, decided by the owner: names go in the private part.

## Problem and evidence

**Where the state changes.** `Engine.state` is `package private(set)` (`Sources/KokoPlatform/Engine/Engine.swift:28`), and the only calls that change it are in `Engine.process` (`:439`): the event's own `state.handle` (`:454`), the landed parks before it (`:444`) and the rules and profiles re-handled after a renumber (`:520-521`). Issue 24's `logChanges` (`:601`) compares the state before and after there, so a field it compares cannot change unseen. The lines below add the fields it does not compare yet. The settings are different: `Engine.settings` is changed in place at about ten sites (`Engine+Settings.swift:7-254`, `Engine+Variants.swift:15`, `Engine+VariantRecovery.swift:89`, `Engine.swift:549`). Each change is saved through `writeSettings` (`Engine+Settings.swift:271`), so that is where the settings line goes.

**What the diff leaves out today** (`Sources/KokoPlatform/Engine/EventChangeLines.swift:23-58`). It compares windows, zone placements, numbers, app rules, preferred displays, focus display, places, bursts, displays, the desk reassert and the active profile. It does not compare:
- **Workspaces made, deleted or renamed**, nor their variants: count, active variant, names (`Workspace.swift:14, 19, 21`). Only the command shows, for example `#40 chooseVariant …`, with no before or after.
- **Saved arrangements** (`WorkspaceState.swift:20`, by profile name, then by combination): saved, replaced or removed. A profile removal deletes its arrangements, and a slot rename re-keys them and can overwrite one (08 P1-51).
- **The display profile list** (`displayProfiles`): only the active profile is compared.
- **The desk view** (`Desk.swift:17`, `normal`, `building` or `showingAll`) and the build display (`:21`).

Four bugs of `bug-audit-2026-11-30` sit in these fields: 01 (an arrangement removed while another profile is active), 04 (repeated workspace numbers in state.json), 05 (two monitor combinations overwriting one arrangement) and 06 (a saved variant missing). For each, the day file would show the command but not what it changed.

**What the files say today:**
- **state.json** (`Engine+RuntimeState.swift:12-24`): when the file is missing or reads fine, nothing is logged; only an unreadable file writes `runtime state unreadable, set aside`. A successful write logs nothing, and a failed one writes `runtime state not written`.
- **settings.json** (`Sources/KokoPlatform/Settings/LiveSettingsFile.swift:44-90`): when the file is missing or reads fine, nothing is logged; it logs only hotkeys or variants it cannot use and a file set aside. A successful save (`Engine+Settings.swift:302`) logs nothing, and a failed one writes `Settings write failed. … (error <code>)` (`Engine+VariantRecovery.swift:34-36`). The day file shows rule and profile counts through the `processed` lines of `appRulesChanged` and `displayProfilesChanged`; border colour and width, bar inset, hotkeys and templates never appear.
- **Writes skipped.** `writeSettings` and the state write return early on `guard !mirrors.blocked, await settleUncertainMirror()` (`Engine+Settings.swift:281`, `Engine+RuntimeState.swift:79`). Once `mirrors.blocked` is set (`Engine+VariantRecovery.swift:68`), every later state.json and settings.json write of the run is skipped, with a HUD text and no line in the file ([validate-12-13-14](../work/mvp-ranking/validate-12-13-14.md), P1-30).

Lines (each change line starts with the event's index and no `#`, as Issue 24's do):

| Line | When | Category, level |
|---|---|---|
| `<n> workspace <id> created` / `deleted` / `renamed` | a workspace id appears, goes, or keeps its id with another name. The name, or old -> new, is the private part | `events`, notice |
| `<n> variants ws <id> <count> active <i> -> <count> active <i>` | a workspace's variant count, active variant or variant names changed. The names before -> after are the private part | `events`, notice |
| `<n> arrangement <saved/replaced/removed> profile <i> workspaces <w>` | a `savedArrangements[profile][combination]` entry appears, changes or goes. `<i>` is the profile's index in the profile list after the event (before it, for a removal), `none` when no profile has that name. The profile name and combination are the private part | `events`, notice |
| `<n> profiles <a> -> <b>: added <x> removed <y> changed <z>` | the profile list changed. The names of each group are the private part | `events`, notice |
| `<n> view <normal/building/showingAll> -> <…>` and `<n> build display <d/none> -> <d/none>` | `desk.view` or `desk.buildDisplay` changed | `events`, notice |
| `state.json loaded: schema <v>, workspaces <w>, windows <k>, places <p>, saved arrangements <a>` / `state.json missing` | at launch, in `readRuntimeState`. The set-aside line stays | `runtime-state`, notice |
| `settings.json loaded: profiles <p>, app rules <r>, variant definitions <v>, templates <t>, hotkeys <default/custom>` / `settings.json missing; created from the defaults` | at launch, in `LiveSettingsFile.load`. The set-aside and hotkeys lines stay | `settings`, notice |
| `settings.json written: <field> …` | after each successful save, with the fields actually saved (after `writeSettings` adds or removes `variants`). `focusBorderWidth`, `barTopInset` and `accordionPadding` carry `=<value>`; the other fields are named only | `settings`, notice |
| `state.json write skipped: variant mirror <blocked/unsettled>` / `settings.json write skipped: …` | the first skip of that file after a write of it succeeded, or since launch. Later skips write nothing until a write of that file succeeds | `runtime-state` / `settings`, `.error` |

None of the lines starts with `#<digits> `, `hotkey `, `url `, `announce on` or `dropped park of window`, so the e2e oracle reads the `events` ones as `other` (`e2e/src/oracles/events.ts:36-41`). Volume: rare. The change lines come from user actions; the load lines once per launch; the settings line once per save.

Multiple displays: saved arrangements are keyed by display combination and the build display is a display, so both lines concern several displays. Neither was read on two.

## Acceptance criteria

- [ ] **Workspaces and variants:** creating, deleting and renaming a workspace, and adding, renaming, removing or choosing a variant, each write the line above with the right counts, active index and private names. An event that changes none of these writes none.
- [ ] **Saved arrangements:** saving a new arrangement, saving over one, removing one, and removing a profile that held one each write the line above. When a slot rename re-keys arrangements, the line says which entries were removed and which saved.
- [ ] **Profiles:** adding, removing and editing a profile write the profiles line with the right counts.
- [ ] **View:** entering and leaving build mode and show all write the view line, and the build display line when the build display changes.
- [ ] **state.json at launch:** a launch from a state.json writes the loaded line with its counts; a launch with none writes `state.json missing`. A set-aside file keeps its line.
- [ ] **settings.json at launch:** each of the three outcomes writes its line, with the counts.
- [ ] **settings.json written:** a change of border width writes `settings.json written: focusBorderWidth=<w>`; a variant change saved through the mirror names `variants`. A failed save writes no `written` line.
- [ ] **Skipped:** with the variant mirror blocked, the first skipped write of each file writes its line at `.error` and the next skips write none.
- [ ] **Private:** no workspace, variant or profile name, and no combination, is in a line's public text.
- [ ] **No oracle prefix:** no new line starts with an oracle prefix.
- [ ] **Tests, written first and seen failing:**
  - `EventChangeLinesTests`: one pure test for each change line on constructed states, and one where nothing of these changed;
  - `LiveSettingsFileTests`: the three load outcomes in a temp folder, read back from the log;
  - an Engine wiring test through a temp-folder `EventLogFile` (`Tests/KokoPlatformTests/EventLogTests.swift:8-20`): the state.json loaded or missing line at launch, and `settings.json written` after a setting change;
  - `VariantMirrorRecoveryTests`: a blocked mirror writes each skipped line once;
  - `e2e/src/oracles/events.test.ts`: a fixture for each new `events` line shape, parsed as `other`.

## Comments

- 2026-12-03: Filed and triaged to `ready-for-agent` on the owner's request, after Issue 09. Not built and not reproduced live.
- 2026-12-03: Left out, and still in their Issues:
  - 08: P1-52's skip counts and P1-53's swap partner (both need the core to return them; the app-rule and number changes themselves are already Issue 24's lines), P1-139's outcome enum, P2-60 and P2-81;
  - 14: the decode-notes collector and every per-entry drop reason, the `.bad` copy replaced, the save over an unreadable settings file (P1-34, the data loss that `bug-audit-2026-12-01/issues/05` fixes), the reconcile line (P1-32), and every setting refusal and prompt line;
  - a line on every state.json write: it is written after every changing event, and the diff already says what changed.
- 2026-12-03: The landed parks applied at `Engine.swift:444` change the state before `before` is taken (`:450`), so the diff never shows them. This Issue does not change that; the landing is the parked window's position, not a change in what the user sees.
- 2026-12-03: Land after Issue 09: both touch the Engine, 09 in `process` and this one in `EventChangeLines`, `Engine+RuntimeState`, `Engine+Settings` and `LiveSettingsFile`.
- 2026-12-03: No `E2E:` line: the lines change nothing on the desk, and the oracle parses them as `other` (a fixture test covers that).
