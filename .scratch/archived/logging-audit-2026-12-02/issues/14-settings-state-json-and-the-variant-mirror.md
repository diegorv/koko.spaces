# 14: Loading, saving and dropping settings, state.json and variant-mirror data leaves a line in the day file

**Status:** wontfix
**Blocked by:** 04, 05, 10

**What to build:** Every lenient decode of settings.json and state.json reports where it fell back to a default or dropped an entry, through decode notes that the loaders write after decoding. The loaders write a load summary line, the save path says what it overwrote or dropped, and every accepted or refused setting change writes a line. The variant-mirror and state.json write paths write their skips and outcomes too.

Source: logging audit 2026-12-02 ([report](../report.md), section 8, Issue 14)
Decisions: D1 (decided by the owner: the private part reaches the day file in a separate `private` field, printed only with `koko log --private`); D2 (decided by the owner: `.debug` rows go to the `debug-*.jsonl` tier); D4 (recommended, open at triage: new prefix-free lines in `events`, the `processed` line untouched); D8 (recommended, open at triage: a process-wide sink for the loaders and services that are not injected)

## Problem and evidence

Paths: `P/` is `Sources/KokoPlatform/`, `C/` is `Sources/KokoCore/`, `S/` is `Sources/KokoSpaces/`. Lines are in category `events` at `.notice` unless the row says otherwise. `R` means the call site is a bare `Logger` today and needs the routing of Issue 05; the failure text helper is Issue 04's. Volume is rare or once per run unless stated.

Two related Issues stay as they are. `.scratch/bug-audit-2026-12-01/issues/05-preserve-unedited-profile-data.md` covers a settings write that rewrites untouched entries from the sanitized decode (P1-34 and P1-38 show its cause): the decode notes and the save lines here make that loss visible, they do not fix it. The save of an undecodable file with no `.bad` copy (P1-34) is also only logged here.

Decode notes (report section 6.2, layer 4). A collector is passed in `JSONDecoder.userInfo` under a `CodingUserInfoKey`. Each lenient decoder appends `.rejected(path, reason)` where it falls back today (`try?`, `?? default`, `compactMap`). The platform loaders (`LiveSettingsFile`, `LiveRuntimeStateFile`, the variant mirror) write the notes after decoding: keys and closed reasons are public, values are private. The collector is a `Sendable` final class guarded by `Mutex` from the Synchronization module, so the core stays free of `os` (ADR-0002). Not checked in the audit: the exact value type `userInfo` takes in the current Foundation (`any Sendable`); check it first.

state.json and the variant mirror:

| ID | Where | Silent today | Proposed line | Level, file |
|---|---|---|---|---|
| P1-29 | `P/Engine/Engine+RuntimeState.swift:16-29`, `:138-144`; `C/RuntimeState/RuntimeStateCodec.swift:33-39`; `C/Workspace/WorkspaceState.swift:221-248`; `P/RuntimeState/LiveRuntimeStateFile.swift:20-37` | A missing or good state.json is silent. A refused or broken one logs `<Type> <case index>` with the key path private, and only in the unified log. A waiting place that does not decode is dropped by `LenientPlace` (`try?`). One bad key loses the whole desk | `state.json loaded schema <v> workspaces <w> windows <k> places <p> dropped places <d>` / `state.json missing` / `state.json set aside: <keyNotFound/typeMismatch/refused schema <n> (build <m>)> at <keys>` | `.fault` for set aside, R |
| P1-30 | `P/Engine/Engine+RuntimeState.swift:83`; `P/Engine/Engine+Settings.swift:281` | State and settings writes are skipped while the mirror is blocked or unsettled | `state.json write skipped: mirror <blocked/unsettled>`, once per transition | Y |
| P1-31 | `Engine+RuntimeState.swift:110-127`; `P/BarSnapshot/LiveBarSnapshotFile.swift:18-21` | The bar snapshot is skipped when the state write failed; a failure to write it is in a bare `bar-snapshot` category | `bar snapshot skipped: state write failed`; the write failure through `EventLog` | R |
| P1-32 | `P/Engine/Engine+VariantRecovery.swift:44-80`; `C/RuntimeState/VariantMirror.swift:26-42`; `RuntimeStateCodec.swift:59-61` | The reconcile outcome, and a mirror intent that is unreadable (`try?` gives nil), are unlogged | `variant reconcile intent <present/absent/unreadable> receipt <match/no> applied [..] ambiguous [..] ignoredRemoval [..] archive <y/n>` | R |
| P1-33 | `Engine+VariantRecovery.swift:92-112` | `settleUncertainMirror` outcomes, including the HUD-only "changed during recovery" | `variant mirror settle <confirmed desired/confirmed previous/conflict/unreadable>` | R |
| P2-09 | `Engine+RuntimeState.swift:39-101`; `C/RuntimeState/RuntimeStateChange.swift:19-49` | A state.json write succeeds with no line, and the change classification is unrecorded | `state.json written <bytes> by <n> <other/titles/quit>` | `.debug`, per write |
| P2-10 | `Engine+RuntimeState.swift:118-127`; `P/BarSnapshot/LiveDeskChangeNotifier.swift:16-19`; `C/BarSnapshot/BarSnapshot.swift:123-143` | The snapshot is written and the bar notified with no line | `bar snapshot written; notified` | `.debug`, per change |
| P2-11 | `Engine+VariantRecovery.swift:114-135` | Mirror retry guards and attempts | `variant mirror retry <scheduled/skipped: <reason>/done/failed>` | Y |
| P2-12 | `Engine+VariantRecovery.swift:84-88` | The receipt is withheld when the settings variants differ | `variant receipt <stored/withheld>` | Y |
| P2-69 | `C/Workspace/WorkspaceState+VariantDefinitions.swift:13-14` | The write side of `settings.variants` | `variants mirrored ws [..]` | Y |
| P1-43 | `C/Settings/VariantSeat.swift:22-28`; `WorkspaceState+VariantDefinitions.swift:63-151` (not opened in full by the audit) | Adoption drops seats past the zone count, workspaces without a number, and blank or duplicate variant names | `variants adopted ws <num>: variants <v> dropped seats <s> dropped names <d>` | Y |

P1-43 and P2-69 are written inside the reducer (`WorkspaceState+VariantDefinitions.swift`) and need the notes Issue 10 defines, so this Issue also waits on 10.

Settings load, save and decode:

| ID | Where | Silent today | Proposed line | Level, file |
|---|---|---|---|---|
| P1-34 | `P/Settings/LiveSettingsFile.swift:96-104` | `save` decodes the file on disk with `try?`. An undecodable file is overwritten with no `.bad` copy. A decodable one is rewritten from the decoded value, with the entries koko could not read dropped | `settings save: on-disk file unreadable (<reason>), replaced` / `settings save: <n> entries koko could not read were dropped` | `.error`, R |
| P1-35 | `LiveSettingsFile.swift:146`; `P/RuntimeState/LiveRuntimeStateFile.swift:35` | Setting a file aside deletes the earlier `.bad` copy first | `<file>.bad replaced (previous copy deleted)` | R |
| P1-36 | `C/Settings/SettingsCodec.swift:43-58`; `LiveSettingsFile.swift:47-82`, `:142-173` | A fatal decode logs `<Type> <case index>`; the key path is private; the lines at `:63-64` and `:68-69` print the error text public. The path of the text half is Issue 04 | `settings unreadable, set aside: <keyNotFound schemaVersion/typeMismatch at barTopInset/unsupported schema 7 (reads 1)>`, keys only | `.error`, R |
| P1-37 | `C/Settings/UserSettings+Codable.swift:21-30`, `:42`, `:53-78`; `C/Displays/FocusBorderSettings.swift:49-67`; `C/Displays/BarTopInset.swift:10-13`; `C/Zones/AccordionPadding.swift:8-10` | A wrong-typed or out-of-range key silently becomes the default (a bad colour becomes no border) | decode note: `settings key <name> rejected (<wrongType/outOfRange/notFinite/badColour>), using <default>` | R, at most once per run |
| P1-38 | `UserSettings+Codable.swift:43-50`, `:81-111`; `C/Displays/DisplayProfile.swift:26-36`; `C/Displays/SlotRule.swift:24-30` | Profiles are all-or-nothing: one bad rule drops every profile and the active one; preferences are dropped or collapsed in random order | `settings profiles unreadable at <keys>: <n> dropped`; `profile <i> preference key <k> dropped`; `active profile not among <n>`; profile names private | R |
| P1-39 | `C/Settings/AppRule.swift:88-105` | Rule entries are dropped (undecodable, out of range, empty, duplicate) and then saved away | `settings appRules[<i>] dropped (<reason>)`; `kept <k> of <n>`; the bundle id is private | R |
| P1-40 | `VariantSeat.swift:35-51`; `C/Settings/VariantDefinition.swift:31-38`; `C/Zones/TemplateAccordion.swift:33-50`; `C/Zones/Template.swift:25-31`; `C/Hotkeys/HotkeySettings+Codable.swift:12-39` | Seats, accordion marks and template zones are dropped; one bad hotkey resets all 13 | `settings variants[<n>][<i>].seats[<j>] dropped (<reason>)`; `hotkeys unreadable at <path>: all 13 reset` | R |
| P1-41 | `Engine+Settings.swift:307-316`; `Engine+VariantRecovery.swift:37-40` | A failed write is logged with `(error <code>)` only: no type, no domain, unified-only | `<action> failed: <Type> <domain> <code> errno <e> stage <s>`, through Issue 04's helper | R |
| P1-42 | `Engine+Settings.swift:287`, `:292-300` | `variants` is subtracted from a save, or re-added from the durable mirror, silently | `settings save fields [..] variants <from mirror/written/withheld: <reason>>` | Y, per save |
| P2-15 | `LiveSettingsFile.swift:94-114` | A settings save succeeds with no line | `settings saved fields [..] bytes <b>` | Y, per save |
| P2-44 | `LiveSettingsFile.swift:43-86`; `S/KokoSpacesApp.swift:41-57`; `C/Settings/UserSettings.swift:131-144` | A load that succeeds, and the first-launch import of defaults, are silent | `settings loaded schema <v> profiles <p> rules <r> templates <t> hotkeys <default/custom>` / `settings created from defaults` | Y, once per run |
| P2-93 | `C/Settings/WaitingPlaceSettings.swift:43-81` | `logText` prints 2 of the 6 values | all six values | Y, once per run |

P2-93's `logText` is used only by `EventLogLine.swift:144`, in the `processed` line of the `setWaitingPlaceSettings` event. Printing six values changes the args words of that one `processed` line. The oracle pattern (`e2e/src/oracles/events.ts:37`) accepts any args words, and `e2e/src` does not mention the event. The other Issues of this audit keep the `processed` line byte-identical, so triage may prefer to put the six values on the `settings loaded` line of P2-44.

Settings changes and prompts:

| ID | Where | Silent today | Proposed line | Level, file |
|---|---|---|---|---|
| P1-44 | `P/Engine/Engine+Templates.swift:29`, `:31`, `:105-112`; `C/Settings/UserSettings+Templates.swift:9-55`; `S/TemplateOverwriteConfirmation.swift:17-19` | Template save, rename and overwrite return a `Bool` that is discarded (`_ =`) or end in `guard ... return` | `template <save/rename/overwrite> <done zones <z>/refused <blank/taken/noZones/notFound/builtIn>>`; the name is private | Y |
| P1-45 | `Engine+Settings.swift:14`, `:24`, `:33`, `:43`, `:56`; `C/Workspace/WorkspaceState+Accordion.swift:164-168`; `S/SettingsWindowView.swift:125`, `:270`, `:283` | An invalid border width, bar inset, accordion padding, hotkey set or rule number is refused with a bare `return` | `setting <name> refused: <reason>` | Y |
| P1-46 | `S/SettingsWindowView.swift:262`, `:323-329` | A colour that does not convert to sRGB is dropped | `setting focusBorderColor refused: not sRGB` | Y |
| P1-47 | `P/LoginItem/LaunchAtLogin.swift:46-68`; `P/LoginItem/LiveLoginItemService.swift:12-21`; `SettingsWindowView.swift:108`, `:114` | Only failures are logged, with no code; `notFound` and unknown fold into `notRegistered`; status changes are unlogged | `login item <register/unregister> requested -> <raw status>`; `login item status <a> -> <b>` on change | R |
| P2-16 | `Engine+Settings.swift` (the setters); `SettingsWindowView.swift:125-283`; `C/Settings/UserSettings.swift:113-129` | Accepted setting changes and restore-defaults leave nothing | `setting <name> <old> -> <new>`; `settings restored defaults <hotkeys/appearance>`; numbers public, colour and key combinations private | Y |
| P2-17 | `AppRule.swift:43-58`; `Engine+Settings.swift:56-80`; `C/Command/CommandResolver.swift:871-892`, `:1071-1076` | A rule set or removed: added, updated, removed, or a no-op for an unknown app | `app rule <added/updated/removed/unchanged> ws <num> switch <b> rules <a>-><b>`; the app is private | Y |
| P2-18 | `Engine+Templates.swift` and `Engine+Variants.swift` (the `open*` guards); `S/BuildModePanelView.swift:72`, `:135` | A prompt that is refused to open leaves no trace | `prompt <kind> not opened: <reason>` | Y |
| P2-19 | `P/Engine/Engine+ReadModel.swift:207-213` | A read-model encode failure is returned to the CLI as text only | `read model not encoded: <path>` | `.error`, Y |
| P2-95 | `C/SettingsWindow/SettingsWindowModel.swift:739-749` | App rules whose number has no workspace are shown as orphans and logged nowhere | `app rules orphan <n> numbers [..]`, written when the orphan set changes (the model is rebuilt often) | Y |

The `open*` guards of P2-18 are `openSaveTemplate` (`Engine+Templates.swift:47`), `openRenameTemplate` (`:78`), `openNewVariant` (`Engine+Variants.swift:31`) and `openRenameVariant` (`:58`).

Multi-display status. Load, save, decode and the mirror do not depend on the number of displays. P1-38 concerns display profiles and slot rules; no recorded hand check loaded and matched a profile on two displays for this behavior, so it is untested there. Every other row here is independent of the display count.

## Acceptance criteria

- [ ] Decode notes exist for settings.json and state.json: a bad key in each lenient decoder of P1-29 and P1-37 to P1-40 produces a `.rejected(path, reason)` note, the default is kept, and the loader writes one line per note with keys and closed reasons public and values in the `private` field.
- [ ] Each load writes a summary line (`settings loaded ...`, `state.json loaded ...`, or the missing, created or set-aside variant), at `.fault` or `.error` where the row says so.
- [ ] The save path writes what it overwrote or dropped (P1-34, P1-35, P1-42, P2-15). The loss itself is not fixed here; bug-audit-2026-12-01 Issue 05 owns it.
- [ ] Every accepted or refused setting change writes a line (P1-44 to P1-47, P2-16 to P2-18, P2-95), and a failed write has a type, a domain and a code in the text (P1-41).
- [ ] Rows marked `.debug` (P2-09, P2-10) go to the debug tier and not to `events`.
- [ ] The `processed` line is byte-identical except where P2-93 is decided as written above. No new line starts with `#<digits> `, `hotkey `, `url `, `announce on` or `dropped park of window`. The oracle fixture test shows each new line parses as `other`.
- [ ] Tests, written first and seen failing: decoding fixtures with one bad key each, asserting the notes and the kept defaults; the loaders written with the recording sink of Issue 03 and read back; the save path over an undecodable file and over a file with an entry koko cannot read.
E2E: quick, day-04

## Comments

- 2026-12-02: Filed from the logging audit at 62443f28. Line numbers are at that commit. Not reproduced live.
- 2026-12-02: Re-checked at 62443f28: `Sources/` is unchanged since the audit's 1af3eea8 and every cited range exists. settings-01 would cover this area but is not written yet, so the E2E line does not name it.
- 2026-12-03: Moved to Issue 27, cut: P1-29 (the state.json loaded or missing line; the set-aside detail and the dropped places stay here), P1-30 (the skipped writes, once per run of skips), P2-15 (the saved fields, without the byte count) and P2-44 (the settings.json load line). Everything else stays here.
- 2026-12-03: Closed as `wontfix` on the owner's choice, after the review of the remaining Issues against the code at b5214e59 ([review](../work/review-2026-12-03/review.md)). Its remaining slice moved to Issue 29: P2-93's four waiting-place and burst values on the `settings.json loaded` line, and P1-41 (`reportMirrorProblem`, the same fix as Issue 04's). Dropped: the decode-notes collector, the per-entry drop reasons, the setting-refusal and prompt lines and the `.debug` rows. koko's files can be rebuilt, and the data-loss bug is `bug-audit-2026-12-01` Issue 05. If an offline variant edit lands on the wrong owner again (`bug-audit-2026-12-01` Issue 14), add the edited numbers to the `Variant recovery copies` line.
