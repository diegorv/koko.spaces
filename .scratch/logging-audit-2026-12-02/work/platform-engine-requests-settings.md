# Logging audit: platform-engine-requests-settings

Slice: `Sources/KokoPlatform/Engine/` `Engine+Command`, `EngineRequest`, `Engine+ReadModel`, `Engine+Settings`, `Engine+Templates`, `Engine+Variants`. Read in full; nothing under Sources/, Tests/, docs/ or e2e/ was edited.

## 1. Files read

| File | Lines |
|---|---|
| Sources/KokoPlatform/Engine/Engine+Command.swift | 106 |
| Sources/KokoPlatform/Engine/EngineRequest.swift | 99 |
| Sources/KokoPlatform/Engine/Engine+ReadModel.swift | 221 |
| Sources/KokoPlatform/Engine/Engine+Settings.swift | 319 |
| Sources/KokoPlatform/Engine/Engine+Templates.swift | 113 |
| Sources/KokoPlatform/Engine/Engine+Variants.swift | 88 |

Total 946. Context also read (not part of the slice, to judge coverage): Engine.swift `answer`/`process`/`perform`/`read`/`quit`, Engine+VariantRecovery.swift (`reportMirrorProblem`, `settleUncertainMirror`, `scheduleMirrorRetry`), Settings/LiveSettingsFile.swift, CommandSocket/LiveCommandSocketServer.swift `answer`, CommandSocket/CommandLogLine.swift, EventLogFile/EventLog.swift, e2e/src/oracles/events.ts, KokoSpaces/WorkspacesPageView.swift and SettingsWindowView.swift call sites.

## 2. Existing logs

The slice has no `Logger`, `EventLog` or `print` call of its own. Traces that touch it come from outside:

| Where | Category | Level | Public / private | Day file? | Problem |
|---|---|---|---|---|---|
| Engine+Settings.swift:309 -> Engine+VariantRecovery.swift:39 `reportMirrorProblem` (settings write failed) | variant-recovery | .error | public: "Settings write failed. Check settings.json access and retry." + "(error <NSError.code>)"; no private part | No (bare Logger) | Vague: no field names, no error domain (code 513 vs POSIX 13 vs 1 are indistinguishable without the domain), no "uncertain" or "retry scheduled" flag. Fires for every field, not only variants. No HUD. Not in the day files. After it, a non-variant setting (hotkeys, border, rules) is lost for the rest of the run, with no retry. |
| Engine.swift `process` -> EventLogLine.processed (events) for every event this slice sends via `send(...)`: `.setAccordionPadding` (Settings.swift:36, 256), `.addVariant` (Variants.swift:45), `.renameVariant` (Variants.swift:71), `.appRulesChanged` via `sendAppRules` (Settings.swift:59) | events | .default for these kinds | `#N kind ... queued Q ... effects C`; the variant name is not in the line | Yes | Fine as is. Does not say that the settings file was or was not written. |
| LiveCommandSocketServer.answer -> CommandLogLine.handled, for every CLI request that reaches `Engine.reply(to:app:)` and `commandReply` | socket | .default for mutations and any failure, .debug for successful reads | public: command name, flags, `-> ok [changed] rev ... ended [...]` or `-> <error code> rev ...`, `wait/took ms`; private: selectors, names, bundle ids, failure message and choices | Yes (public part) | Good for CLI. Gaps: (a) requests from the Settings window never go through the socket, so they have no line (platform-engine-requests-settings-04); (b) the day file keeps the error code but loses the human reason, since that is private; (c) `changed` parts of a revision conflict are not in the line. |

Direct log calls in the slice: 0. Problems: 0 (the one problem row sits in another file).

## 3. Gaps

Notes on proposed lines. All go through `self.eventLog` (category `events`), the only one besides `socket` that reaches the day files. None may start with `#<n> `, `hotkey `, `url `, `announce on` or `dropped park of window`, because `e2e/src/oracles/events.ts` parses those prefixes; anything else becomes `{type:"other"}` and is harmless. "Fields" are `SettingsField` case names (non-sensitive, public).

### P1

**platform-engine-requests-settings-01** | Engine+Settings.swift:307-316 (catch in `writeSettings`) | `writeSettings`
- Silent today: a failed `saveSettings` is logged only by `reportMirrorProblem` (bare Logger, generic text, code without domain). For any non-variants field (hotkeys, border, accordion padding, rules, profiles, templates) the in-memory `settings` keeps the new value but the file does not, nothing retries and the user is not told. The next successful write of another field does not repair it, since `take(fields, ...)` only writes the fields it is given.
- Undiagnosable bug: "I changed my hotkeys / saved a template, relaunched and it was gone". Today you only see `Settings write failed (error 513)` in the unified log, not which field, not the domain, and only if the 16 h window has not passed.
- Proposed: category events, `.error`, public `settings write failed fields [<names>] error <domain> <code> uncertain <true|false> retry <scheduled|none>`; private `<error description>` (can hold a path). Keep `reportMirrorProblem`'s call; add this one next to it.
- Day file: yes. Volume: rare. Priority P1.

**platform-engine-requests-settings-02** | Engine+Settings.swift:281 (`guard !mirrors.blocked, await settleUncertainMirror() else { return }`) | `writeSettings`
- Silent today: if the archive failed at launch (`mirrors.blocked`) or the earlier uncertain write cannot be verified, the whole settings write returns with no line. `settleUncertainMirror` logs only on its own `catch` and announces on the HUD (not the log) when the files diverge; its `guard let files ..., let desired ...` returns false silently. From then on, every Settings change of that run (all fields, not just variants) is dropped.
- Undiagnosable bug: every setting the user changes in one session is lost after relaunch, with nothing in the logs naming this write as dropped (only a one-off earlier line at launch).
- Proposed: events, `.error`, public `settings write dropped fields [<names>] reason <blocked|mirror unverified>`; no private part. Day file: yes. Volume: rare, but repeats once per setting change while the state lasts. Priority P1.

**platform-engine-requests-settings-03** | Engine+Settings.swift:287, 292-300 (`fields.subtracting([.variants])`, `guard !fields.isEmpty else { return }`) | `writeSettings`
- Silent today: `writeSettings([.variants])` (called from Engine.swift after `updateVariantDefinitions`) removes `.variants` from the fields unless the runtime intent was made durable (`currentIntent == durable` and `durable != confirmed`). If it was not, the fields end up empty and the write is skipped with no trace. The same happens when `afterLaunch` is false.
- Undiagnosable bug: a variant that was added or renamed shows in `state.json` but not in `settings.json` variants after a relaunch, and nothing says the mirror write was skipped or why.
- Proposed: events, `.default`, public `settings write skipped fields [<requested>]: <variants not durable|variants unchanged|koko not launched>`; no private part. Day file: yes. Volume: per variant or zone-layout change, so tens per session; fine at .notice. Priority P1.

**platform-engine-requests-settings-04** | Engine+ReadModel.swift:23 (`reply(to:app:)` with `app: ""`), Engine+Settings.swift:121-128 `changeProfile`, 134-141 `setPreferredSlot`, 189-194 `changeArrangement`, 161-168 (profile-changed refusal in `arrangementReply`), Engine+Command.swift:53-59 | commands that start in the Settings window
- Silent today: the socket line is the only trace of a command's outcome and it is written by `LiveCommandSocketServer.answer`. WorkspacesPageView.perform (move/swap/rename/delete/new/variant buttons), DisplaysPageView (profiles, display rules, arrangements) and the preferred-slot picker call `engine.reply(to:app: "")`, `changeProfile`, `setPreferredSlot`, `changeArrangement` directly. The refusal text goes to the window only. A save/apply/remove of an arrangement, a profile switch, a workspace delete, an apply of a template: no line says it was asked, refused (and why) or applied, apart from the `processed` lines of the events that ran.
- Undiagnosable bug: "I pressed Apply arrangement in Settings and the windows did not move" or "Delete workspace refused" : the refusal code (`unknown_workspace`, `refused`, `not_ready`, `not_trusted`, `revision_conflict`) and the guard "the active profile is now X, not Y" leave no trace.
- Proposed: events, `.default`, public `settings window <command name> -> <ok [changed] | error code>`, reusing `CommandLogLine.handled`/`parts` (build the `CommandRequest` in the three wrappers so the line has the same shape as the socket line, prefixed `settings window `); private selectors, names and failure message. Day file: yes. Volume: per click. Priority P1.

**platform-engine-requests-settings-05** | Engine+Templates.swift:29, 31 (`_ = self.settings.overwriteTemplate(...)`, `_ = self.settings.saveTemplate(...)`) | `saveTemplateReply`
- Silent today: the Bool result is thrown away on the claim that `resolveSave` already checked. If it ever returns false the settings are not changed, yet `writeSettings` still runs and the reply says `wroteSettings: true, changed`. The CLI then reports a save that did not happen.
- Undiagnosable bug: `koko save` says ok and the template is missing from `koko templates`; the socket line says `ok changed`.
- Proposed: events, `.error`, public `save template: settings refused a save the resolver accepted overwrite <true|false> zones <n>`; private template name. Day file: yes. Volume: never in a healthy build (invariant check). Priority P1.

**platform-engine-requests-settings-06** | Engine+Templates.swift:105-112 (`overwriteTemplate(named:)`, guard at 106-110) | `overwriteTemplate`
- Silent today: the Overwrite confirmation sheet calls this; the guard returns for three different reasons (not in build mode, no zones on the build display, no template of that name, plus a refused `settings.overwriteTemplate`) and the user gets nothing back. Build mode can end, or the display can lose its zones, while the sheet is open.
- Undiagnosable bug: "I confirmed Overwrite and the template is unchanged".
- Proposed: events, `.default`, public on drop `overwrite template dropped: <not building|no zones|no such template>`, on success `overwrite template saved zones <n> accordions <m>`; private the name. Day file: yes. Volume: per user action. Priority P1.

**platform-engine-requests-settings-07** | Engine+Settings.swift:261-267 (`beginHotkeyRecording`, `endHotkeyRecording`) | hotkey recording flag
- Silent today: `isRecordingHotkey = true` makes HotkeyService register an empty table (HotkeyService.swift:82-91). Any path that never calls `endHotkeyRecording` leaves every hotkey dead (a recorder that is not stopped, a window closed in a way `onDisappear`/`onChange` miss). No line marks the start, the end or the length of the period.
- Undiagnosable bug: "all my hotkeys stopped working until I relaunched". The `hotkey ...` event lines simply stop, and nothing says the table was emptied on purpose.
- Proposed: events, `.default`, public `recording hotkey began` and `recording hotkey ended after <ms> ms` (do not start the text with `hotkey `: the oracle regex `^(hotkey|url) ` would parse it as an input event). No private part. Day file: yes. Volume: rare. Priority P1.

### P2

**platform-engine-requests-settings-08** | Engine+Settings.swift:271-305 (`writeSettings` success path) | `writeSettings`
- Silent today: a successful write leaves no line, and neither does queuing one. The order of writes (chained on `previous` and `runtime`) is invisible.
- Undiagnosable bug: "did this change reach settings.json before the crash/quit?" cannot be answered.
- Proposed: events, `.default`, public `settings written fields [<names>] took <ms> ms` after `try await saveSettings` returns (plus, at `.debug`, `settings write queued fields [<names>]` at line 272). Day file: yes for the written line. Volume: per settings change or variant change; tens per session. Priority P2.

**platform-engine-requests-settings-09** | Engine+Settings.swift:290-291 (`newerIntent`, `enqueueMirrorRetry`) and 311-315 (`mirrors.needsRetry`, `mirrors.uncertain`, `scheduleMirrorRetry`) | `writeSettings`
- Silent today: the choice to hold back a newer runtime intent, queue a mirror retry, mark the write uncertain or schedule a 1 s retry has no line. `scheduleMirrorRetry` returns silently when `retryForID == id` or the shutdown is clean (Engine+VariantRecovery.swift:114-116), which is where a retry can be dropped without a trace.
- Undiagnosable bug: variants differ between `state.json` and `settings.json` after a failed write and you cannot tell whether a retry ran.
- Proposed: events, `.default`, public `variant mirror retry queued reason <newer intent|write failed uncertain|write failed prepare>`; no private part. Day file: yes. Volume: rare. Priority P2.

**platform-engine-requests-settings-10** | Engine+Settings.swift:14 (`setFocusBorderWidth`), 24 (`setBarTopInset`), 33 (`setAccordionPadding`), 43 (`setHotkeys`), 56 (`setAppRule`) | guard-and-return setters
- Silent today: an invalid width, inset, padding, a hotkey set with a `problem`, or a rule number outside 1...9 returns with nothing changed and no line. The Settings view validates hotkeys before the call (`row.recording` gives `.refused`), but sliders and the stepper do not tell the engine's verdict.
- Undiagnosable bug: "I set the border to 0.5 and it never took" (the change is dropped, the control may show the old value).
- Proposed: events, `.default`, public `setting refused <focusBorderWidth|barTopInset|accordionPadding|hotkeys|appRule> value <number>` (for hotkeys: `problem <unbindableKey|noModifier|commandOnly|boundTwice>`, no key names). Day file: yes. Volume: rare (UI-side validation first), but per slider step if the UI does not validate: if so use `.debug`. Priority P2.

**platform-engine-requests-settings-11** | Engine+Settings.swift:6-9, 13-17, 23-27, 32-37, 42-46, 55-60, 244-247, 253-257 | the setters, `restoreDefaultHotkeys`, `restoreDefaultAppearance`
- Silent today: a user changing a setting leaves no trace except the later `appRulesChanged` or `setAccordionPadding` `processed` line (only for two of the eight).
- Undiagnosable bug: "border width went back to the default": was it a restore, a slider or a settings file edit? Impossible to tell.
- Proposed: events, `.default`, public `setting changed <focusBorderColor|focusBorderWidth|barTopInset|accordionPadding|hotkeys|appRule> <old> -> <new>` (numbers; color as on/off; hotkeys as binding count; for `setAppRule` `workspace <n|none> switch <bool>`); private the bundle id for `setAppRule`; `settings restored defaults hotkeys` and `settings restored defaults appearance`. A slider drag may send many values: log at `.default` only from `writeSettings` (gap 08) and keep this at `.debug` if the control calls the setter on every drag step. Day file: yes if .default. Priority P2.

**platform-engine-requests-settings-12** | Engine+Settings.swift:78-82 (`ruleReply`), 102-111 (`profileReply`), 173-179 (`arrangementReply` rules), 202-214 `takeRuleSettings` | rule, profile and arrangement writes
- Silent today: what `takeRuleSettings` or the profile code put into the settings (rules count, profiles changed, active profile changed) is not logged; only the fields reach `writeSettings`. Names (profile, app) are user-typed.
- Undiagnosable bug: "my display profile switched back after relaunch": nothing says the active profile was replaced in settings, by which command or by `chooseProfile`.
- Proposed: events, `.default`, public `settings rules <n> -> <m> profiles <n> -> <m> active profile changed <true|false>`; private profile and app names. Day file: yes. Volume: per command. Priority P2.

**platform-engine-requests-settings-13** | Engine+Settings.swift:224-235 (`renumberRuleSettings`, guard at 230) | renumber follows into settings
- Silent today: after a reorder, renumber or delete, the settings' app rules and profile preferred displays are renumbered. Only the first changed workspace (`.first`) names the change. Nothing records old -> new or that nothing moved.
- Undiagnosable bug: "my rule for workspace 3 now points to workspace 2 after I deleted one".
- Proposed: events, `.default`, public `settings follow renumber <old|none> -> <new|none>` and `settings follow renumber: none moved` at `.debug`. Day file: yes for the first. Volume: per reorder/renumber/delete. Priority P2.

**platform-engine-requests-settings-14** | Engine+Templates.swift:26-40 (`saveTemplateReply` success), and dry run at 35-40 | `saveTemplateReply`
- Silent today: a save writes settings and returns `events: []`, so no `processed` line exists for it either. The socket line says `ok changed`, nothing says which template number or kind (new or overwrite) or how many zones.
- Proposed: events, `.default`, public `template saved overwrite <bool> zones <n> accordions <m> total templates <k>`; private the name. Day file: yes. Volume: per CLI save. Priority P2.

**platform-engine-requests-settings-15** | Engine+Templates.swift:58-66 (`confirmSaveTemplate`, guard 59-63), 88-92 (`confirmRenameTemplate`, guard 89), 47-51 (`openSaveTemplate`) | template prompts
- Silent today: a blank or taken name, no zones, no open prompt, or a rename target that vanished returns with no line; success also leaves none (the rename and save only reach `writeSettings`).
- Undiagnosable bug: "Save as template did nothing" when the prompt stayed open or when the call came in with no prompt (state mismatch).
- Proposed: events, `.default`, public `template save refused <no prompt|blank|taken|no zones>`, `template renamed`, `template saved zones <n>`; private the name. Day file: yes. Volume: per user action. Priority P2.

**platform-engine-requests-settings-16** | Engine+Variants.swift:21-26 (`buildWorkspace`), 32 (`openNewVariant`), 42-44 (`confirmNewVariant`), 59 (`openRenameVariant`), 68-70 (`confirmRenameVariant`) | variant prompts
- Silent today: nine variants already, build mode over, no prompt open, blank or taken name, index gone: all return with no line. The sent `.addVariant`/`.renameVariant` shows in a `processed` line, but the refusal does not.
- Undiagnosable bug: "New variant did nothing" at the nine-variant limit; "rename lost" after the variant list shifted.
- Proposed: events, `.default`, public `variant prompt <new|rename> refused <not building|no prompt|limit nine|blank|taken|index gone>`; private the name. Day file: yes. Volume: per user action. Priority P2.

**platform-engine-requests-settings-17** | Engine+ReadModel.swift:207-213 (catch in `.state`) | `reply(to:)`
- Silent today: an encode failure becomes `refused` with `cannot encode the read model: <error>` in the reply only. The socket line keeps the public code `refused`; the message is private and dropped from the day file.
- Undiagnosable bug: `koko state` fails with `refused` and nothing in the day files tells it was the encoder (and which error).
- Proposed: events, `.error`, public `state encode failed error <domain> <code>`; private the error text. Day file: yes. Volume: rare. Priority P2.

### P3

**platform-engine-requests-settings-18** | Engine+Variants.swift:11-17 (`updateVariantDefinitions`) | trace
- Silent: `settings.variants` replaced (or skipped before launch) with no line. Proposed: events, `.debug`, `variant definitions changed workspaces [<numbers>]` / `variant definitions unchanged koko not launched`. Day file: no. Volume: per event that moves zones or variants; a divider drag could be many, hence `.debug`. P3.

**platform-engine-requests-settings-19** | Engine+Templates.swift:69-71, 78-82, 95-97; Engine+Variants.swift:50-52, 76-78, 81-87 | open/cancel prompts and `closePrompts`
- Silent: prompt lifecycle. Proposed: events, `.debug`, `prompt <template save|template rename|variant new|variant rename> opened|cancelled|closed by another prompt`; no private part. Volume: per user action. P3.

**platform-engine-requests-settings-20** | Engine+Settings.swift:78-79, 102-103, 173-176; 212 | resolver success without the expected event, and `takeRuleSettings` no change
- Silent: a successful resolution whose first event is not `appRulesChanged`/`displayProfilesChanged` writes nothing and says nothing (a future resolver change would silently lose a rule); `takeRuleSettings` with equal rules and profiles writes nothing. Proposed: events, `.debug`, `settings rules unchanged: nothing written` and `.error` `settings rule command succeeded without a rules event` (the second is an invariant, never in a healthy build). Day file: only the error. P3.

**platform-engine-requests-settings-21** | Engine+ReadModel.swift:153, 162, 172, 178, 190, 197, 203, 206; 168-169 | reads that find no stream; rules fallback
- Silent: each read that gets nil (stream finished) answers `shutting_down`; the socket line covers the CLI, the Settings window path does not. `.rules` shows an empty `preferredDisplays` when `activeProfile` names no profile, which hides a stale active profile. Proposed: events, `.debug`, `read <name> -> shutting down` and `rules: active profile <n|none> has no profile entry`. Day file: no. P3.

**platform-engine-requests-settings-22** | Engine+Command.swift:40-59, 87-89 | reply details
- Silent: the `changed` parts of a revision conflict, `wroteSettings`, `changedSavedArrangements` and `isFocusOnly` are not in the socket line (only `changed`). Proposed: events, `.default`, `revision conflict current <rev> changed [<parts>|unknown]` (only when `changed` has the parts); optional `.debug` `command effect settings <bool> arrangements <bool> focusOnly <bool>`. Day file: yes for the conflict. Volume: rare. P3.

**platform-engine-requests-settings-23** | Engine+Settings.swift:280, 292-299 | `writeSettings` branches
- Silent: `prepareVariantLaunch()` run by a settings write before the launch, and the branch that publishes the durable variants with `mirrors.intentID` versus the confirmed ones. Proposed: events, `.debug`, `settings write prepared variant launch` and `settings write variants <durable|confirmed> receipt <short id|none>`. Day file: no. P3.

EngineRequest.swift (99 lines): no behavior of its own (types only: `EngineResolution`, `EngineMutation`, `EngineRefusal`, `EngineOutcome`, `EngineReply`). It decides nothing and talks to no system. The refusals it names are created in `Engine.answer` (Engine.swift:529-543) and `perform` (285-291); neither writes a line, so a refusal of an `app: ""` request is untraced (see 04). Another auditor owns Engine.swift.

## 4. Cross-cutting notes for the lead

- One settings-trace helper in the Engine would close 01, 02, 03, 08, 09, 11, 12, 13: `logSettings(_ fields: Set<SettingsField>, ...)` that prints sorted case names (`String(describing:)` on the enum is non-sensitive and public).
- `reportMirrorProblem` (variant-recovery category, bare Logger) should also go through `eventLog` at `.error`, with `NSError.domain` plus `code`, and say which field failed. Today its text is the same for every settings write failure, and it is not in the day files.
- No HUD or log tells the user that a non-variant setting failed to persist. A `hud.announce` on 01/02 is worth considering (a product decision for the owner).
- The socket line covers every CLI request, but Settings window requests (`app == ""`) have no line at all. Cheapest fix: make `changeProfile`, `setPreferredSlot`, `changeArrangement` and `reply(to:app: "")` build a `CommandRequest` and reuse `CommandLogLine.handled`, with a prefix such as `settings window`.
- Oracle caution: `e2e/src/oracles/events.ts` parses lines that begin with `#N`, `hotkey `, `url `, `announce on` and `dropped park of window`. New lines must not start with those words (the recording lines in 07 must not start with `hotkey`).
- Confirm and refuse paths on user prompts (templates, variants) are all silent guard-and-return; a small `refused(reason)` helper (reason as an enum, like `DroppedParkReason`) in `EventLogLine` would keep the texts uniform and testable.
- The invalid-input guards in the setters are a test seam only if the UI does not validate first: check the call sites before choosing `.default` or `.debug` for 10/11 (slider drags may call setters per step).
- Coverage of this slice depends on neighbours the other auditors own: Engine+VariantRecovery (`settleUncertainMirror` returns false silently at its first guard, and the divergence case only announces on the HUD), and HotkeyService (re-registration after `isRecordingHotkey`).
