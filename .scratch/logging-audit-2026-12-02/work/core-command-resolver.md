# Logging audit: core-command-resolver

Slice: the pure command layer of KokoCore. It turns a `koko` command's selectors, against the current state, into events or a refusal. It cannot log (no `os` import, ADR-0002).

## 1. Files read

| File | Lines | Read in full |
|---|---|---|
| Sources/KokoCore/Command/CommandResolver.swift | 1200 | yes |
| Sources/KokoCore/Command/ProfileChange.swift | 174 | yes (the file reports 174 lines in `wc`) |
| Sources/KokoCore/Command/ArrangementAction.swift | 10 | yes |

Read beyond the slice, to verify claims, as excerpts only: Engine+Command.swift, Engine+Settings.swift (profileReply, arrangementReply, renumberRuleSettings), Engine.swift `answer`, CommandSocket/CommandLogLine.swift (the `handled` line), WorkspaceState+Handle.swift `displayProfilesChanged`, AppRule.swift `rules(_:setting:to:switch:)`, EventLogLine.swift `kind`.

`ArrangementAction.swift` is a three-case enum with no logic, so it holds no gap. It only matters because the request-to-line mapping in CommandLogLine names the cases (`arrangement-apply`, `arrangement-remove`).

How the slice reaches a log today:

- A CLI/socket command is resolved in `Engine.commandReply` (Engine+Command.swift:15-70). That function has no logger. A refusal becomes `.failure(.refused(code, message, choices))` and is turned into a `CommandReply.Failure`.
- The only trace of that refusal is the socket `handled` line (CommandLogLine.swift). Its public part is `-> <failure.code.rawValue> rev N`. Its private part is `message` and `choices`, which the day file drops.
  - Almost every refusal in this slice has `code == .refused` or `.usage`. The day file therefore knows "refused" and nothing else.
- A successful command logs `ok [changed] rev N display D acted ws/window/variant ended [..]`. It carries no event list, no `wroteSettings`, no no-op reason and no counts. `messages` are private.
- The Settings window and the status menu bypass the socket and call the same resolvers. These are `Engine.changeProfile`, `setPreferredSlot`, `changeArrangement` (Engine+Settings.swift:118-165), `resolveSave` (Engine+Templates.swift:19) and `savedArrangementLine` (Engine+Menu.swift:22). A refusal there returns its message to the UI and is written nowhere.
- Each event the resolver emits is later logged by `Engine.process` as one `events` line (kind, shown before/after, effect count). No field ties it to the request that caused it.
- A dry run (`isDryRun`) runs `after.handle` on a copy (Engine.swift:547). It produces no Engine line, and only the socket line says it was a dry run.

## 2. Existing logs

| file:line | category | level | public | private | reaches day file? | problem |
|---|---|---|---|---|---|---|
| (none: the three files have no log call; `KokoCore` has no `os` import) | | | | | | |

Adjacent logging that covers this slice (outside it, listed so the lead can judge the gaps):

| where | what it records | problem |
|---|---|---|
| CommandSocket/CommandLogLine.swift:253-277 (`outcome(of:)`, `hidden(of:)`), level at :72 | `handled` line per request. Failure: public `code rev N`, private `message`, `choices`. Success: `ok [changed] rev N display D acted ws/window/variant ended [..]`, private `messages`, names. | (a) `refused` and `usage` cover about 45 different refusals, so the day file cannot tell which one. (b) Success does not say `wroteSettings`, the event kinds, or why there were no events. (c) `acted` has no variant name or number for hidden workspaces, and `display` is empty for a hidden one. |
| Engine+Command.swift:36-37 (`.failure` branch) | nothing | Resolver refusals are not logged by the Engine, so any non-socket caller (Settings window, status menu) is silent. |
| Engine.swift `answer` (:529-564) | nothing | `notTrusted`, `notReady`, `revisionConflict` and `shuttingDown` refusals have no line outside the socket one. |

## 3. Gaps, ordered by priority

Conventions. "Engine" means `Sources/KokoPlatform/Engine`. "Socket line" means the `handled` line of CommandLogLine.swift. All new lines proposed for the day file use `EventLog(.events)` (or the socket `EventLog`) at `.notice`, as the day file only keeps those. A "reason slug" is a short kebab-case value from a closed enum, which is safe as a public value under SW-28. The core would return it next to the message, so purity is kept.

### P1

**core-command-resolver-01. Refusal reason is lost: every refusal shows as `refused`/`usage`.**
- Where: CommandResolver.swift:103, 189, 213, 215, 240, 310, 341, 376, 414, 436, 481, 485, 512, 535, 599, 629, 691, 727, 753, 804-805, 841, 843, 854, 857, 880, 890, 907, 964, 976, 991, 1040, 1062, 1092, 1106 (`showAllRefusal`), plus the private helpers `refused` (:1096) and `showAllRefusal` (:1105). In ProfileChange.swift: 52, 54, 71, 73, 76, 88, 99, 109, 119. The `usage` failures at CommandResolver 921, 1046 and ProfileChange 149, 163 have the same shape.
- Silent today: the Engine turns the failure into a reply and logs nothing. The socket line keeps only the code, because `message` and `choices` are private.
- Bug that could not be diagnosed: a script ran `koko switch 2 --display 1` overnight and nothing moved. The day file says `switch ... -> refused rev 41`. It cannot tell show-all-is-on (:1109) from build-mode-is-on (:1113) from "workspace is shown on another display" (:103) from "no front window". Each needs a different fix. Messages that hold only static text could be public, but messages that embed a typed name (`workspace \(workspace.name)`) cannot.
- Proposal: add `reason: RefusalReason` to `CommandReply.Failure`. It is a closed enum, with `refused(_:)` taking it as an argument. Suggested slugs: `show-all-on`, `build-mode-on`, `name-prompt-open`, `shown-on-other-display`, `not-shown-on-any-display`, `needs-number`, `no-target-display`, `no-front-window`, `window-not-shown`, `window-left-alone`, `blank-name`, `number-out-of-range`, `delete-into-self`, `keeps-one-per-display`, `variant-limit`, `keeps-one-variant`, `variant-name-taken`, `gather-needs-shown`, `template-exists`, `builtin-template`, `no-zones-to-save`, `blank-bundle-id`, `no-active-profile`, `desk-empty`, `combination-differs`, `workspace-has-no-number`, `profile-name-blank`, `profile-exists`, `slot-name-invalid`, `rule-needs-match`, `bad-uuid`, `rule-exists`.
  - Socket line: `-> refused reason <slug> rev N`.
  - Engine: a new `.notice` line in the `.failure` branch of `commandReply` (Engine+Command.swift:36) that covers the non-socket callers. Its text: `command refused: <command kind> <code> reason <slug>`. The command kind comes from the caller (static, no selector).
  - Private part: the existing `message` and `choices`.
- Day file: yes. Volume: per refused request, rare.
- Priority: P1.

**core-command-resolver-02. Settings window and status menu refusals are written nowhere.**
- Where: Engine+Settings.swift:118-131 (`changeProfile`), :133-141 (`setPreferredSlot`), :186-192 (`changeArrangement`), Engine+Templates.swift:19-36 (`resolveSave` from the menu), Engine+Menu.swift:22. These call `ProfileChange.applied` (ProfileChange.swift:44), `resolvePrefer` (CommandResolver.swift:902), `resolveArrangement` (:961) and `resolveSave` (:830). Each returns `failure.message` to the UI.
- Silent today: a refusal reaches the UI as text. If the user dismisses it or never sees it, there is no trace. No socket line exists for these paths, so even the code is lost.
- Bug that could not be diagnosed: "I clicked Apply arrangement on the Displays page and nothing happened". The cause was `an arrangement applies only to its own combination` (:991), or the profile had changed while the confirmation was open (Engine+Settings.swift:155-160). The log has no record of either.
- Proposal: Engine logs at the call site, not the resolver. Category `events`, `.notice`: `settings action refused: <profile|prefer|arrangement-save|arrangement-apply|arrangement-remove|template-save> reason <slug>`. Also log the success: `settings action done: <same> changed true|false`. The reason slug comes from gap 01. The stale-profile refusal at Engine+Settings.swift:155 needs its own slug, `profile-changed-while-open`.
- Day file: yes. Volume: per user click, rare.
- Priority: P1.

**core-command-resolver-03. A refusal or no-op whose cause is `frontWindow(on:)` collapses five causes into "no front window".**
- Where: CommandResolver.swift:213-216 (`resolveSend`), :236-241 (`resolveZone`). `state.targetDisplay` nil and `state.frontWindow(on:)` nil both give `refused("no front window")`. In `resolveZone` the zone check at :236 runs first with `noSuchZone(number, on: state.targetDisplay, ...)`, so with no target display the reply is "No zone N" with empty `choices` (:396 `?? []`).
- `frontWindow(on:)` (WorkspaceState+Send.swift:183-188) returns nil when no member is focused, the member's window is not shown, is parked, is not at its frame, or is left alone. The caller cannot tell which.
- Bug that could not be diagnosed: `koko zone 2` refused with "no front window" while the user was looking at a window. It could be that the window was `parked` by a pending move, or that the frame had not yet matched. No log says which.
- Proposal: a pure diagnostic in the core, `state.frontWindowRefusal(on:) -> FrontWindowRefusal`, and the resolver returns its slug through gap 01: `no-target-display`, `no-window-on-display`, `front-not-shown`, `front-parked`, `front-not-at-frame`, `front-left-alone`. Log text: `refused: no front window reason <slug>`. Public: the slug only. The target display key may be public (a display key is an id).
- Day file: yes (it rides gap 01's line). Volume: rare.
- Priority: P1.

**core-command-resolver-04. A resolver no-op (no events) is an `ok` with no reason and no Engine line.**
- Where: CommandResolver.swift:149-150 (`move-workspace`, already on that display), :183-184 (`swap`), :221 (`send` to the window's own workspace), :288 (`send --window`), :440 (`renumber` to the same number), :515 (`show-all` already on or already off), :930 (`prefer` unchanged), :945 (`profile`/`display-rule` unchanged: `use` of the active profile, `addUUID` of a UUID already there, ProfileChange.swift:103), :1074 (`rule-set` same rule, and `rule-remove` of an app with no rule, which is `success` rather than a failure).
- Silent today: with no events there is no Engine line. The socket line shows `ok rev N` with no `changed` word, which is the only hint.
- Bug that could not be diagnosed: "koko move-workspace 3 --display 2 did nothing". The log cannot tell "already shown there" from "the command failed after ok". Same for `koko rule-remove com.foo` when the rule never existed (the user thinks it was removed).
- Proposal: `Resolved` gets `noop: NoopReason?` (closed enum: `already-shown-there`, `already-own-workspace`, `already-numbered`, `show-all-already-on`, `show-all-already-off`, `preference-unchanged`, `profile-unchanged`, `uuid-already-present`, `rule-unchanged`, `no-such-rule`). Socket line: `ok noop <slug> rev N`. Where the command went through `Engine.commandReply`, the Engine may log the same text itself for non-socket callers.
- Day file: yes. Volume: rare.
- Priority: P1.

**core-command-resolver-05. `delete` silently removes rules and preferred displays from the settings, and moves windows.**
- Where: CommandResolver.swift:487-502 (`resolveDelete`). The counts exist only in `messages` (:488 `moved`, :491-496 `removed`) and `wroteSettings: !removed.isEmpty` (:502). The settings change itself happens in `Engine.renumberRuleSettings` (Engine+Settings.swift:224-235), which returns a `Bool` and logs nothing.
- Also `count` (:487) filters `workspace.members` by `state.windows[$0.window] != nil`. A member whose window is not tracked is neither counted nor visibly handled.
- Bug that could not be diagnosed: "my rule for Slack to workspace 4 disappeared". Deleting workspace 4 removed it. The `delete <ws> display D into <id|auto>` Engine line does not say rules were removed, and the messages are private.
- Proposal: Engine.renumberRuleSettings logs (category `events`, `.notice`): `settings renumbered: workspace number <old|none> -> <new|none>, app rules <before> -> <after>, preferred displays changed <n>`. Numbers only; bundle ids stay out. For the command, the socket line adds `wrote settings true` and the counts from the structured data below. `CommandResolution` gets `movedWindows: Int`, `removedRules: Int`, `removedPreferences: Int`, so counts do not have to be parsed out of `messages`.
- Day file: yes. Volume: per delete / renumber, rare.
- Priority: P1.

**core-command-resolver-06. `renumber` to a number another workspace holds swaps them and re-keys rules, silently.**
- Where: CommandResolver.swift:435-441 (`resolveRenumber`) emits `renumberWorkspace(id, to:)` only. AppRule.swift `renumbered` (:60-71) says "the entries of each number move to the other", and Engine+Settings.swift:224-233 applies it to `settings.appRules` and the profiles' preferences. `.first` takes only the first moved workspace, which is enough for a swap but is an unlogged decision.
- Silent today: the `renumberWorkspace <id> to <n>` line names one workspace. The partner that got the old number and the number of rules and preferences that moved with the numbers are not logged.
- Bug that could not be diagnosed: "workspace 3 is now 5 and my Mail rule goes to the wrong workspace". It is a legal swap that rewrote the rule, with no trace.
- Proposal: covered by the `renumberRuleSettings` line of gap 05. Add the partner: `renumber: workspace <id> #<old> -> #<new>, partner <id|none> #<new> -> #<old>`. Source: the Engine diffs `before.workspaces` and `state.workspaces` (it already does this in `renumberRuleSettings`).
- Day file: yes. Volume: rare.
- Priority: P1.

**core-command-resolver-07. `profile remove` drops saved arrangements and the active profile; `display-rule rename` re-keys data; `display-rule remove` can leave dangling references.**
- Where: ProfileChange.swift:57-64 (`remove`: `if profiles[index].name == active { active = nil }`, then the profile goes), :108-125 (`renameRule` rewrites `preferredDisplays` through `SlotRule.renamed`), :93-97 (`removeRule` removes the rule only, so `preferredDisplays` keeps the slot name). The core side is WorkspaceState+Handle.swift `displayProfilesChanged` (about :150-175): a removed profile takes its `savedArrangements` with it, and a "rename" is detected by a heuristic (same rule count, a slot string changed in place).
- Silent today: the Engine line is `displayProfilesChanged profiles N active set|none`. It does not say a profile left, that arrangements were deleted, that the active profile became none, how many preferences were re-keyed, or how many arrangements were re-keyed.
- Bug that could not be diagnosed: "my saved arrangement for the dock setup is gone". The cause was `koko profile remove Work` three days ago. The active profile also became none, so every display preference stopped applying. I did not verify what the core does with a preference whose slot no longer exists after `removeRule`.
- Proposal: `ProfileChange.applied` returns a small `Report` (pure value, e.g. `removedProfile: Bool`, `clearedActive: Bool`, `renamedPreferences: Int`, `preferencesLeftDangling: Int`). The Engine (`profileReply`, Engine+Settings.swift:97-112) logs `profile change: <add|remove|use|add-rule|remove-rule|add-uuid|rename-rule> profiles <n> active set|none, arrangements dropped <n>, preferences re-keyed <n>, dangling <n>`. The arrangement counts come from diffing `before.savedArrangements` and `after.savedArrangements` (the pattern already used at Engine+Settings.swift:152-153). Profile and slot names are private.
- Day file: yes. Volume: rare.
- Priority: P1.

**core-command-resolver-08. `arrangement save` rewrites the settings' app rules and its counts live only in messages.**
- Where: CommandResolver.swift:972-985. `state.appRulesFromDesk(mergedInto: rules)` replaces and extends the rules (:978-979). The reply's second message is `App rules: N from the desk` (private). `ruleChange` (:1071-1076) sets `wroteSettings`.
- Silent today: `saveArrangement` and `appRulesChanged rules N` are two Engine lines. `N` is the count after, so you cannot see how many rules were added or changed. The saved window count and workspace count are not logged.
- Bug that could not be diagnosed: "after I saved my arrangement, Slack opens on another workspace". The save rewrote the Slack rule from where the window sat on the desk.
- Proposal: the Engine's `arrangementReply` already has a `refine` closure with `before` and `after`. There, log `arrangement saved: windows <n> workspaces <n>, app rules <before> -> <after> (changed <c>, added <a>)`. The combination is private (it holds slot names).
- Day file: yes. Volume: rare.
- Priority: P1.

### P2

**core-command-resolver-09. `arrangement apply` / `remove` outcome is invisible; `apply` refusal compares strings strictly.**
- Where: CommandResolver.swift:986-1010. `combination == current` (:989) is a case-sensitive string compare. `savedArrangement` (:1037-1050) trims the typed combination and returns `usage` when it is not saved. `.remove` can remove the connected combination's own arrangement (:1000-1004) with no warning.
- Silent today: `applyArrangement` has an Engine line with an effect count. No line says how many windows moved, parked or restored, or that nothing matched. A saved arrangement that matches no tracked window restores nothing, with no trace.
- Bug that could not be diagnosed: "apply arrangement only moved two of six windows".
- Proposal: Engine (`arrangementReply` refine) logs `arrangement applied: members <saved> placed <n> missing <m>` and `arrangement removed`. The placed/missing counts need the core to expose them (a pure diff of `before.windows` against `after.windows`, or the effects list). The refusal reason is covered by gap 01 (`combination-differs`, plus the count of saved combinations, public).
- Day file: yes. Volume: rare.
- Priority: P2.

**core-command-resolver-10. The effects the resolver's events produced are counted, never named.**
- Where: every `Resolved.events` array. `Engine.answer` (Engine.swift:552) sums `effects` but only the Engine line's count survives. The socket line has no event kinds.
- Silent today: a `switchToOwnDisplay` that parks six windows and a `switchToOwnDisplay` that parks none are the same line apart from the effect count.
- Bug that could not be diagnosed: "koko send moved the window but it came back".
- Proposal: add `events [kind ...]` to the socket line (reuse `EventLogLine.kind`), and a request-sequence number shared by the socket line and the `events` lines it caused, so lines can be joined. Logging the whole effects list belongs to the Engine/EffectDispatcher slices, so I only flag it.
- Day file: yes. Volume: one extra line per command.
- Priority: P2.

**core-command-resolver-11. `switch` without `--display`: which display a hidden workspace goes to is decided silently.**
- Where: CommandResolver.swift:81-90. `shownOn ?? state.ownDisplay(of: workspace)`. `ownDisplay` (WorkspaceState+Switch.swift:69-78) chooses among the preferred display, the display the last member parked on, and the main display, and returns nil while no main display is known.
- Silent today: the reply and the Engine line show which display won (`display D`, `desk.shown`), never why.
- Bug that could not be diagnosed: "koko switch 3 put workspace 3 on the laptop screen, not the monitor". It might have been the preference, the parking display or the main-display fallback.
- Proposal: core returns `OwnDisplayReason` (`shown`, `preferred`, `parked-display`, `main-fallback`). Log it in the socket line (`display D via <reason>`) and in the Engine's `switchToOwnDisplay` line for hotkey callers.
- Day file: yes. Volume: per switch, low.
- Priority: P2.

**core-command-resolver-12. `resolveSeat` conflates "no variant zones" with an empty list.**
- Where: CommandResolver.swift:719-725. `index.flatMap { state.variantZones(...) } ?? []`. A nil from `variantZones` (workspace index missing, variant has no layout for this display configuration) and a layout with zero zones both give `No zone N in variant V` with empty `choices`.
- Silent today: the user is told the zone does not exist, with nothing to choose from, and the log shows `refused`.
- Bug that could not be diagnosed: `koko seat com.foo --zone 2` refused on a laptop-only setup because the variant only has zones for the two-monitor configuration.
- Proposal: reason slugs `variant-has-no-layout-for-configuration` and `zone-out-of-range` (gap 01), and the Engine logs the current configuration key (a hash or count of displays, not slot names).
- Day file: yes. Volume: rare.
- Priority: P2.

**core-command-resolver-13. `seat` / `unseat` outcome and `unseat` of an app that is not seated are silent.**
- Where: CommandResolver.swift:734-739 (`seatApp`), :754-758 (`unseatApp`). The resolver does not check that the app is seated. The `isOpen` advice at :729-733 is a private message.
- Silent today: Engine line `seatApp zone N variant V in W` or `unseatApp ...`. No line says whether the seat changed, replaced another seat, or was already empty.
- Proposal: Engine diffs the workspace's variant seats before/after and logs `seat: zone <n> variant <v> in <ws> replaced <true|false>` / `unseat: ... removed <true|false>`. The app is private. The no-op case goes through gap 04.
- Day file: yes. Volume: rare.
- Priority: P2.

**core-command-resolver-14. `variant --gather` simulates the gather on a copy and drops its effects.**
- Where: CommandResolver.swift:602-607. `var applied = state; _ = applied.handle(.applyVariant(...))`, then `applied.gatherable(on:)` supplies the messages. `?? ""` at :605 hides a missing source workspace.
- Silent today: the real gather moves windows, and only a private message names them. The Engine's `gather display D` line has an effect count only.
- Proposal: Engine logs `gather: moved <n> windows into <ws> from <k> workspaces`. Counts come from `messages.count - 1` or, better, a structured `movedWindows` in `CommandResolution` (same field as gap 05).
- Day file: yes. Volume: rare.
- Priority: P2.

**core-command-resolver-15. `save` of a template: `--overwrite` with a new name silently saves a new template.**
- Where: CommandResolver.swift:848-853. When `settings.refusal(forTemplateName:)` is not `.taken` the result is `overwrites: false` whatever `overwrite` says. The zones come from `target.arrangements[state.currentConfiguration]?.zoneLayout?.zones` (:842), so the template saved depends on the current display configuration, silently.
- Bug that could not be diagnosed: "I saved with --overwrite and now there are two templates". Or "the template saved has 2 zones, the workspace has 3 on the big monitor".
- Proposal: the platform (Engine+Templates.swift, after the settings write) logs `template saved: zones <n> accordions <m> overwrote <bool> requestedOverwrite <bool>`. Name private. On a failed settings write, an `.error` line belongs to the settings slice.
- Day file: yes. Volume: rare.
- Priority: P2.

**core-command-resolver-16. `rule-set` / `rule-remove` change the settings with no before/after record.**
- Where: CommandResolver.swift:871-892 and :1071-1076. `AppRule.rules(_:setting:to:switch:)` (AppRule.swift:43-58) updates in place and keeps the existing `switch` flag when `switch` is nil (:50). Remove drops every rule of the app (`removeAll`, :55). `Engine.ruleReply` then writes the settings (Engine+Settings.swift:62-80).
- Silent today: `appRulesChanged rules N` has the count after only. It does not say add, update or remove, or whether the switch flag changed.
- Proposal: Engine (`ruleReply`): `app rule <added|updated|removed|unchanged>: workspace <n> switch <bool> rules <before> -> <after>`. Bundle id private.
- Day file: yes. Volume: rare.
- Priority: P2.

**core-command-resolver-17. `prefer` can refuse "no active profile" while the settings name one.**
- Where: CommandResolver.swift:906-908. `profiles.firstIndex(where: { $0.name == active })` is an exact, case-sensitive match against the settings' `activeProfile`. `ProfileChange` matches names without case (ProfileChange.swift:136), and `resolveArrangement` reads `state.activeProfile` (the core's copy, :964). Two sources of truth.
- Silent today: if the settings' active name matches no profile (a hand-edited file), `koko prefer` says "no active profile; koko profile use <name> chooses one" while `koko profile` lists one as active.
- Proposal: with gap 01, a separate slug `active-profile-not-found`, plus a log at the Engine when it reads `settings.activeProfile` that matches none of `settings.profiles` (public: `active profile not among <n> profiles`). I did not reproduce this; it needs a hand-edited settings file.
- Day file: yes. Volume: rare.
- Priority: P2.

**core-command-resolver-18. `new` creates a workspace whose id and number the core picks.**
- Where: CommandResolver.swift:526-540. A nil or blank name gives "Workspace n", and the core assigns the number (not read here). The created workspace is found afterwards by `CommandReply.Workspace.added` (:1194-1198). `after.workspaces.first { !known.contains($0.id) }` takes the first new id, which is silent if more than one appeared.
- Silent today: Engine line `createWorkspace display D`. The new id and number are not logged. The socket line prints only the name, privately.
- Proposal: Engine logs `workspace created: id <n> number <n|none> display D` once the events have run (in the `refine` of `ReadModel`'s `new` caller, Engine+ReadModel.swift:96). Name private.
- Day file: yes. Volume: rare.
- Priority: P2.

**core-command-resolver-19. `send --window` reports a display and window the rule may then change.**
- Where: CommandResolver.swift:262-292 (`displayAfterSend`), :299-324 (`resolveZone ... window`). The reply's `display` is computed from the pre-event state. The rule "announces a display other than the window's own", which becomes a private message.
- Silent today: the reply's `display` can be nil when the window ends up parked. The park-or-keep decision is not in any line.
- Bug that could not be diagnosed: "koko send --window 123 --workspace 5 made the window disappear". The window was parked because workspace 5 is hidden. The line shows `display` empty only.
- Proposal: socket line adds `window <key> parked|shown` from `displayAfterSend == nil`. Engine's `sendWindow K to W` line gains the visibility result by diffing `before.windows[K].visibility` and `after.windows[K].visibility`.
- Day file: yes. Volume: per send, low.
- Priority: P2.

**core-command-resolver-20. `delete` picks the destination display and workspace through `deleteDestination`, and refuses with a merged message.**
- Where: CommandResolver.swift:483-486. `state.deleteDestination(of:on:)` nil gives either `keepsOnePerDisplay` or `namePromptIsOpen`. The expression `state.namePrompt == nil || keepsOne ? keepsOnePerDisplay : namePromptIsOpen` also covers the "only hidden workspace another display needs" case under a prompt, but with the wrong text. When the delete goes through, the display switched to is silent except by `desk.shown` before/after.
- Proposal: reason slugs `keeps-one-per-display` and `name-prompt-open` (gap 01), and a slug `only-hidden-workspace-reserved` for the third case so it is not reported as the first.
- Day file: yes. Volume: rare.
- Priority: P2.

### P3

**core-command-resolver-21. Selector resolution rules pick silently between readings.**
- Where: CommandResolver.swift:1153-1159 (`workspace(_:in:)`): a one-character digit selector is a number and wins over a workspace named "2"; `id:<n>` is next; anything else is a name. Selectors with a leading zero or a sign (:1177-1180) are treated as names. :785-789 (`variantIndex`): digits-only selects by number, so a variant named "2" is unreachable by name. :1129-1139 (`display`): `focused` is `targetDisplay`, `main` is the main display, a plain number is an ordinal in reading order, anything else a key.
- Silent today: the resolved ids are in the socket line (`acted ws`, `display`), but not which rule resolved them.
- Proposal: `.debug` socket detail `selector kind: number|id|name|ordinal|key|focused|main`. Selector text stays private.
- Day file: no. Volume: per command.
- Priority: P3.

**core-command-resolver-22. A silent normalization of what the user typed.**
- Where: ProfileChange.swift:84-85 (slot trimmed, UUIDs uppercased), :51 (profile name trimmed), :67 (`use` stores the spelled-as-saved name), CommandResolver.swift:923 (`prefer` stores the slot as spelled in `known`), :1041 (arrangement combination trimmed), :561 (template name matched without case), :643 (variant name trimmed in `acted`).
- Proposal: `.debug` on the Engine's profile/rule line when stored text differs from typed (`normalized true`). Typed text stays private.
- Day file: no. Volume: rare.
- Priority: P3.

**core-command-resolver-23. `resolveArrangementShow` and `resolveTemplate` failures and fallbacks.**
- Where: CommandResolver.swift:1016-1023 (`appName` closure may return nil; behaviour is in `SavedArrangementDetail`, not read), :561-564 (`noSuchTemplate`).
- Silent today: reads are logged at `.debug` by the socket line (:72), and a failed read at notice with the code only.
- Proposal: nothing beyond gap 01's slug (`no-saved-arrangement`, `no-such-template`).
- Day file: yes for refusals.
- Priority: P3.

**core-command-resolver-24. Dry-run results are only visible in the reply.**
- Where: `Engine.answer` (Engine.swift:547-555): `after.handle` on a copy, with the effects counted but not logged.
- Proposal: socket line `dry-run` already names it (Parts.isDryRun). Add the would-be event kinds (gap 10) so a dry run can be told from a real run.
- Day file: yes with gap 10. Volume: rare.
- Priority: P3.

## 4. Cross-cutting notes for the lead

1. **The core cannot log, but it can return a reason.** The common fix is two closed enums returned next to the events: `RefusalReason` (gap 01) and `NoopReason` (gap 04). The enums are static public text. Only `message` and `choices` stay private. This one change turns most of the day file's `refused`/`ok` lines into something a person can diagnose, and adds no logging import to KokoCore.
2. **Count the structured facts, do not parse `messages`.** `messages` is private (and Engine-announce text is mixed in). Delete, gather, arrangement save and apply all hide their counts there. Give `CommandResolution` numbers (`movedWindows`, `removedRules`, `removedPreferences`, `wroteSettings`) that the socket line and Engine can print.
3. **Settings-changing commands need a before/after line at the Engine.** `renumberRuleSettings`, `ruleReply`, `profileReply` and `arrangementReply` rewrite `appRules`, profiles, preferences and saved arrangements, and none of them logs. One helper in the Engine, `logSettingsChange(kind:, before:, after:)` for counts only, would cover gaps 05-08, 16 and 02.
4. **Non-socket callers bypass the only refusal log.** The Settings window and the status menu share the resolvers but not the socket line. Log in `Engine.commandReply`'s `.failure` branch (and in `changeProfile` and friends) so both paths record a refusal.
5. **No request id ties a socket line to the `events` lines it caused.** Adding a short sequence number to both (and the event kinds to the socket line) makes "what did this command do" a join instead of a guess.
6. **Out of slice, same pattern:** a hotkey `switchTo` of a workspace another display shows is a silent focus-only move in the reducer (the resolver comment at CommandResolver.swift:62-76 says so), and it has no mark in the `events` line besides an unchanged `desk.shown`. The reducer's `frontWindow(on:)`, `ownDisplay(of:)`, `zoneTarget(of:)` and `deleteDestination` return nil without saying why; the same reason-value approach applies there.
7. **Settings fallbacks in Codable code were not part of this slice.** UserSettings+Codable.swift:47-48 uses `try?` with a `?? [:]` default for `preferredDisplays`, so a malformed preferences object is dropped without a trace. That belongs to the settings slice, but it is the same silent-default pattern.

Not checked: the behaviour of the core after `removeRule` leaves a preference pointing at a missing slot; what `SavedArrangementDetail` does when `appName` is nil; whether `state.targetDisplay` can be nil outside startup. I did not reproduce any of the failures above at run time; each is read from code.
