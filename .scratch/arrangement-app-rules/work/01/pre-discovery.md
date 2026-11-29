# Pre-discovery: Issue 01, saving an arrangement writes the app rules

Read with `.scratch/arrangement-app-rules/issues/01-saving-an-arrangement-writes-the-app-rules.md` and `.scratch/arrangement-app-rules/spec.md`. Every claim below cites a line that was read. "Default" marks a choice the Issue does not make (section 9). The owner may override any default.

## 1. Summary

- A save (`ArrangementAction.save`) also replaces `settings.appRules` with the rules the desk gives, computed by a new pure function on `WorkspaceState`.
- The seam is `CommandResolver.resolveArrangement` (`Sources/KokoCore/Command/CommandResolver.swift:942-985`). It gains a `rules: [AppRule]` input. For `.save` it returns `.saveArrangement(at:)`, then `.appRulesChanged(rules:)` when the list differs, a second message line, and `wroteSettings`.
- `Engine.arrangementReply` (`Sources/KokoPlatform/Engine/Engine+Settings.swift:145-157`) passes `self.settings.appRules`. On a real run it calls `takeRuleSettings(rules:)` inside the resolve closure, the way `ruleReply` does (`:75-84`). There is no new Engine API, no `setAppRule` and no `sendAppRules`.
- The menu, the Settings window and the CLI all go through `arrangementReply`, so all three get the change with no edit at the call sites.

## 2. Code map

| File:line | Role | Changes? |
|---|---|---|
| `Sources/KokoCore/Command/CommandResolver.swift:942-985` | `resolveArrangement(_:in:at:)`. It refuses with no active profile (945) or an empty desk (954-957), then returns one event, one message and a `CommandResolution` without `wroteSettings` (959-960, 982-984). | yes: `rules:` parameter, the `.save` branch |
| `Sources/KokoCore/Command/CommandResolver.swift:1037-1044` | private `ruleChange(rules:to:)`: emits `appRulesChanged` and `wroteSettings` only when the list differs. Use it as the model. | read |
| `Sources/KokoCore/Command/CommandResolver.swift:3-30` | `CommandResolution.wroteSettings`: "wrote the settings, or for a dry run would have: the reply's `changed` is then true". | read |
| `Sources/KokoCore/Workspace/WorkspaceState+AppRules.swift:8-15` | `ruledWorkspace`: reads `state.appRules` and ignores an empty bundle id (9). The new function goes next to it. | yes (add the function, or a sibling file) |
| `Sources/KokoCore/Settings/AppRule.swift:7-16, 36-37, 89-95` | `AppRule(app:workspace:switch:)`. `numbers = 1...9`. `decode` drops an out-of-range number, an empty app, or a second rule for the same app. | read |
| `Sources/KokoCore/Workspace/Member.swift:3-9` | `Member.app: BundleID` (the source of the bundle id), `window: WindowKey?` | read |
| `Sources/KokoCore/Workspace/TrackedWindow.swift:14-15` | `isLeftAlone`: minimized, app hidden or native fullscreen | read |
| `Sources/KokoCore/Workspace/Workspace.swift:11-15` | `number: Int?` (1...9, or nil when all nine were taken). `members: [MemberID: Member]` is a dictionary, so its iteration order is not stable. | read |
| `Sources/KokoCore/Workspace/BundleID.swift:2` | `Hashable` but not `Comparable`, so sort on `rawValue` | read |
| `Sources/KokoCore/ReadModel/ReadModel.swift:367-371` | The member walk to copy: `member.window` -> `state.windows[key]`, optional | read |
| `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:132-134` | `.appRulesChanged` sets `appRules` and returns no effects | read |
| `Sources/KokoCore/Workspace/WorkspaceState.swift:74-78` | `state.appRules` is transient and stays empty until `appRulesChanged`. Do not read it as the current rules. | read |
| `Sources/KokoPlatform/Engine/Engine+Settings.swift:145-157` | `arrangementReply`: `commandReply` with a refine that sets `changedSavedArrangements` and the resolver `resolveArrangement(action, in: state, at: self.wallClock())` | yes |
| `Sources/KokoPlatform/Engine/Engine+Settings.swift:62-85` | `ruleReply`: the pattern to copy. It reads `self.settings.appRules` and, when `!isDryRun` and the resolve succeeded, calls `takeRuleSettings`. It matches only `events.first` (79). | read |
| `Sources/KokoPlatform/Engine/Engine+Settings.swift:175-187` | `takeRuleSettings(rules:profiles:)`: assigns and writes `[.appRules]` only when the list differs | read (call it) |
| `Sources/KokoPlatform/Engine/Engine+Settings.swift:55-60` | `setAppRule` (the Apps page): one app, `writeSettings`, then `sendAppRules()`. This is not the path to use. | read |
| `Sources/KokoPlatform/Engine/Engine+Settings.swift:163-167` | `changeArrangement`: the Settings window. It returns only a refusal's message, so a successful save shows no line there. | read |
| `Sources/KokoPlatform/Engine/Engine+Settings.swift:240-287` | `writeSettings`: chained Tasks. A failure is only logged (`reportMirrorProblem`, 276-284) and is retried only for `.variants`. | read |
| `Sources/KokoPlatform/Engine/Engine+Menu.swift:15-22` | `saveArrangementFromMenu`: the HUD shows `mutation.messages.joined(separator: "\n")` | read |
| `Sources/KokoPlatform/Engine/Engine+ReadModel.swift:149-150` | The CLI's `.arrangement` case calls `arrangementReply` | read |
| `Sources/KokoPlatform/Engine/Engine+Command.swift:21-46` | `commandReply`. `changed = outcome.changed \|\| wroteSettings \|\| changedSavedArrangements \|\| !ended.isEmpty` (44-46) | read |
| `Sources/KokoPlatform/Engine/Engine.swift:525-560` | `answer`: trust, ready, if-rev, then `resolve`. A dry run runs the events on a copy. A real run calls `process` on each event in order. The messages are `resolution.messages + announced`. | read |
| `Sources/KokoPlatform/Engine/EventLogLine.swift:134, 138` | The logs `appRulesChanged rules <count>` and `saveArrangement`. No change is needed. | read |
| `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift:359-361, 501-504` | The replace alert's detail text. The Apps rows come from `appRules` in list order, named by display name, else the bundle id. | read (alert text: owner question) |
| `Tests/KokoCoreTests/CommandResolverTests.swift:2217, 2237` | The two direct `resolveArrangement` calls | yes (new argument) |
| `Tests/KokoPlatformTests/EngineArrangementTests.swift:45-60, 118, 174-183, 273, 290` | `launchedEngine` passes no `saveSettings` and does not keep its `FakeWindowSystem`. The exact message and HUD assertions at 118, 273 and 290 break. | yes |

## 3. Plan

1. Core function, test first. Add `appRulesFromDesk(keepingSwitchOf:)` to `WorkspaceState` (section 4) in `Sources/KokoCore/Workspace/WorkspaceState+AppRules.swift`. Its tests go in a new `Tests/KokoCoreTests/AppRulesFromDeskTests.swift`. Check: `scripts/test-file.sh Tests/KokoCoreTests/AppRulesFromDeskTests.swift` fails first, then passes.
2. Resolver, test first. `resolveArrangement(_:in:rules:at:)` in `CommandResolver.swift`. The `.save` branch appends `.appRulesChanged(rules: new)` when `new != rules`, adds the `App rules:` line and sets `wroteSettings: new != rules`. `apply` and `remove` ignore `rules`. Update `CommandResolverTests.swift:2217, 2237`, and add resolver tests for the message text. Check: run `CommandResolverTests`.
3. Engine wiring, test first. In `arrangementReply`, the resolver closure passes `self.settings.appRules`. On `!isDryRun` and `.success`, it finds `.appRulesChanged(let rules)` anywhere in `resolved.events` and calls `self.takeRuleSettings(rules: rules)`. File: `Engine+Settings.swift:145-157`, and update its doc comment. Check: the Platform tests in section 6.
4. Update the existing exact assertions (`EngineArrangementTests.swift:118, 273, 290`) to the two-line text. This is the new contract, not a weaker test.
5. Docs (section 7) and the manual check (section 6, hand step).
6. Run `swift build --build-tests && scripts/lint.sh` and the suite `swift test && cd e2e && bun test && bun run typecheck` (`.agent-relay-lite/config.json:7, 9`).

## 4. The pure function

**Signature (default):** `package func appRulesFromDesk(keepingSwitchOf current: [AppRule]) -> [AppRule]` on `WorkspaceState`, at the end of `WorkspaceState+AppRules.swift`. The Engine passes `settings.appRules`. Do not read `state.appRules`: it is empty until `appRulesChanged` and can lag behind an Apps-page edit (`WorkspaceState.swift:74-78`, `Engine+Settings.swift:55-60`, `Engine.swift:464-467`, `docs/spec/cli.md:659`).

**Walk:**
- For each `workspace` in `workspaces` and each `member` in `workspace.members.values`:
  - Skip the member unless `member.window` is set and `windows[key]` exists. Use an optional lookup, as `ReadModel.swift:370-371` does. Invariant 2 makes a miss impossible (`WorkspaceState+Invariants.swift:35-51`), so add no other handling.
  - Skip it when `member.app.rawValue.isEmpty`. That is the shared id of apps with no bundle id (`LiveWindowSystem.swift:54`). `ruledWorkspace` ignores it (`WorkspaceState+AppRules.swift:9`) and decode would drop its rule (`AppRule.swift:93`).
  - Left-alone windows count like any member (Default D1). The spec says "windows all in one numbered workspace" and removes a rule only for "an app with no window" (`spec.md:12`), and a left-alone window keeps its membership (`GLOSSARY.md:37-38`). The Issue's line 13 excludes them, which is an owner question.
  - Record `workspace.id` (and its `number`) in the set for `member.app`.
- **Rule:** an app gets a rule exactly when its set holds one workspace and that workspace's `number` is non-nil. Two or more workspaces mean split, so no rule. A single workspace with `number == nil` also gives no rule.
- **Closed apps:** a closed app has no member. `forgetWindow` removes a closed window's member (`WorkspaceState+Membership.swift:113-125`), so its old rule is simply missing from the result. No valid state holds a member with `window == nil`, so do not test one (`Invariant.swift:10-11`).
- **Switch:** `switch` = `current.first { $0.app == app }?.switch ?? false`. The flag is kept even when the workspace changed (`spec.md:14`).
- **Order:** sort by `(workspace, app.rawValue)` ascending with Swift `String <`, which is case-sensitive. Iterating the `members` dictionary is unordered (`Workspace.swift:15`), so the sort is required. A hand-made order is lost on every save. `rule-set` and the Apps page still append new rules last (`AppRule.swift:39-58`).
- **Range:** a non-nil number is always in 1...9 (`Workspace.swift:11-13`, invariant 7 `Invariant.swift:24-25`). It needs no check.
- Parked windows (hidden workspaces) count: they are members, and parking is not left-alone (`TrackedWindow.swift:13-15`). A lid-closed save therefore keeps the rules of apps in hidden workspaces.

## 5. The Engine wiring

- **Where:** inside the `resolver:` closure of `arrangementReply` (`Engine+Settings.swift:156`). The shape:

  ```swift
  resolver: { state in
      let result = CommandResolver.resolveArrangement(action, in: state, rules: self.settings.appRules, at: self.wallClock())
      if !isDryRun, case .success(let resolved) = result,
          let rules = resolved.events.lazy.compactMap({ if case .appRulesChanged(let r) = $0 { r } else { nil } }).first
      { self.takeRuleSettings(rules: rules) }
      return result
  }
  ```
  Do not reuse `ruleReply`, which checks `events.first` (`:79`); the save's first event is `.saveArrangement`.
- **Why inside resolve is safe:** "Once `resolve` succeeds nothing refuses the request" (`Engine+Settings.swift:77`). `answer` checks trust, ready and if-rev before `resolve`, and refuses only on a resolve failure (`Engine.swift:529-537`). The Issue's "after the save succeeds" therefore means "once the save's resolve succeeds".
- **Core in step:** the `.appRulesChanged` event in the same mutation updates `state.appRules` before the reply returns (`Engine.swift:548`, `WorkspaceState+Handle.swift:132-134`). No `sendAppRules` is needed.
- **Event order:** `[.saveArrangement(at:), .appRulesChanged(rules:)]`. Both run in one mutation (`Engine.swift:543-549`), so the order affects only the log order.
- **Refusals:** no active profile (`CommandResolver.swift:945`), an empty desk (`:954`), not trusted, not ready, a stale `--if-rev` and shutting down all fail before or in resolve (`Engine.swift:285-292, 529-533`). None of them writes.
- **Dry run:** the `!isDryRun` guard writes nothing. The reply still carries the message and `wroteSettings`, so `changed` is true when the rules would change (`CommandResolver.swift:15-18`, `Engine+Command.swift:44-46`). Default D3: the dry run prints the `App rules:` line as a preview. It falls out of the resolver at no cost, since messages pass through unchanged (`Engine.swift:559`).
- **Messages (Default D2):** always one second line on a successful save: `App rules: <n> from the desk`, plus `, <m> removed` when m > 0. n is `new.count`. m is the number of rules in `current` whose app has no rule in `new`, for any reason (closed, split, unnumbered). A rule whose workspace changed is not counted in m. No pluralisation: `App rules: 1 from the desk`, `App rules: 0 from the desk, 3 removed`. The HUD joins the lines with `\n` (`Engine+Menu.swift:18`). The Settings window shows no line on success (`Engine+Settings.swift:163-167`).
- **changed:** `wroteSettings = (new != current)` in the save's `CommandResolution`, which `ruleChange` already does (`CommandResolver.swift:1037-1044`). The revision does not move for rules: they are not in the read model (`docs/spec/cli.md:661`, `ReadModel.swift:367-388`).
- **`--if-rev`:** it guards the desk the rules are computed from (bundle ids and membership are in the read model), not `settings.json`. Two writers of the rules are last-writer-wins, as for `rule-set` (`docs/spec/cli.md:663`).
- **Logs:** the event log shows `saveArrangement`, then `appRulesChanged rules <n>` (`EventLogLine.swift:134, 138`). The socket log's private part carries the messages joined by ` / ` (`CommandLogLine.swift`, per the verifiers; not re-read). No log code changes.
- **Failure:** a failed `settings.json` write is only logged and not retried (`Engine+Settings.swift:276-284`), and the reply still reports the rules. That is `rule-set`'s behaviour today. Default D5: keep it.
- **Waiting:** the reply waits for the settings write, by reading the code (not run). `.appRulesChanged` changes `WorkspaceState` equality, so `persist` goes through `startWrite`, which awaits `settingsWriting` (`Engine+RuntimeState.swift:39-43, 75-82`). Tests still `await engine.settingsWriting?.value` before reading the file, as the existing rule tests do. Do not copy "the reply does not wait for the file" (`Engine+Settings.swift:67`, `cli.md:659`) into new docs.

## 6. Tests

Core: a new file `Tests/KokoCoreTests/AppRulesFromDeskTests.swift`. Build states with `Fixtures.launchedState(displays:apps:)` (`Support/Fixtures.swift:111-115`), `Fixtures.app(pid:bundleID:windows:)` (`:64-71`) and `Fixtures.window(_:_:isMinimized:isAppHidden:isFullscreen:)` (`:74-81`). Create workspaces with `.createWorkspace(name:display:)` or `.newWorkspace` (`Event.swift:62, 68`), as `AppRulesTests.desk()` does (`AppRulesTests.swift:115-133`), and move windows with `.sendWindow(key, to:)` (`Event.swift:46`). For an unnumbered workspace, copy `BarSnapshotTests.workspace(_:number:name:in:)` (`BarSnapshotTests.swift:13-17, 27`). Call `expectInvariantsHold(state)` (`Fixtures.swift:149`) on every fixture: it proves the state is one the core can reach. The exact workspace number `.newWorkspace` gives was not checked, so assert numbers through `state.workspaces`.

| Criterion | Test | How it proves the real path |
|---|---|---|
| Issue line 22, order | Bundle ids: `com.github.GitHubClient` and `dev.herdr.app` in ws 2 (these ids are in `EngineEveryDisplayTests.swift:518-520`), `com.ableton.live` in ws 4 (default id, not in the repo), and `com.spotify.client` in ws 5 (`AppRulesTests.swift:17`). Expect `GitHubClient → 2, herdr → 2, live → 4, spotify → 5`. | It calls the production function on a state built by core events. |
| line 23, split | Chrome (`com.google.Chrome`) in ws 1 and ws 3 gets no rule. An app whose only window is in an unnumbered workspace gets no rule. An app in ws 2 and in an unnumbered workspace gets no rule. | same |
| line 23, left-alone | Under D1, a minimized window (`isMinimized: true`) counts: an app whose only window is minimized in ws 2 gets `→ 2`, and an app visible in ws 2 and minimized in ws 3 is split. If the owner chooses exclusion, flip these and add an all-left-alone desk that gives `[]`. | same |
| line 23, "member with no window" | Replace this with "an app whose windows were closed (an observation without it) has no rule and its old rule is gone". | It uses `forgetWindow` through `.observed`, the real close path. |
| new | An empty bundle id app (`bundleID: ""`) gets no rule. | same |
| line 24, switch | `current = [spotify → 3, switch: true]` with Spotify in ws 5 gives `spotify → 5, switch: true`. A new app's rule has `switch: false`. | same |
| line 26, messages (resolver) | In `CommandResolverTests` next to `:2217`, the exact `messages` for `m = 0`, `m > 0` and `n = 0`, `wroteSettings` true or false, and `events` with or without `.appRulesChanged`. | It calls the pure resolver. |

Platform: in `Tests/KokoPlatformTests/EngineArrangementTests.swift`, extend `launchedEngine(apps:settings:hud:)` (`:45-60`) with `saveSettings:`. Keep the `FakeWindowSystem` in a property so the test can append an app (as `EngineRequestTests.swift:23, 28` does). For the real file, use `LiveSettingsFile(folder:)` in a temporary folder, with `saveSettings: { try await file.save($0, fields: $1) }`, decoded with `SettingsCodec.decode` (`EngineSettingsTests.swift:73-101`).

| Criterion | Test | Prior art | Proof |
|---|---|---|---|
| line 25, menu writes the file | `saveArrangementFromMenu()`, then `await engine.settingsWriting?.value`. `SettingsCodec.decode(file)` has the desk's rules, equal to `engine.settings.appRules` and `engine.state.appRules`. | `EngineSettingsTests.swift:73-101`; `EngineRequestTests.swift:2239-2259` | The real `LiveSettingsFile` on disk |
| line 25, the core follows | After the save, append a new window of the ruled app opening on a display that does not show its workspace, then `requestScan()`, `await scanning?.value`, and drain `queuedEventCount`. The window's workspace is the rule's. | `EngineRequestTests.swift:2914-2944` | The real observation and rule path. Opening on a display that already shows the workspace would pass with no rule at all (`WorkspaceState+AppRules.swift:12`). |
| spec.md:24, all three entry points | The same rules from `changeArrangement(.save)` and from the CLI `["arrangement","save"]` (the `mutation(_:on:)` helper of this file). | `EngineArrangementTests.swift:116-118, 264-273` | Each public entry point |
| line 25, dry run | `["arrangement","save","--dry-run"]` leaves `engine.settings.appRules` the same and records no save. Also: after a real save, change a rule with `setAppRule`, then a dry-run save replies `changed: true` and writes nothing. | `EngineArrangementTests.swift:174-183` | The recorder or file sees no write |
| line 25, refusals | No active profile (`settings: UserSettings()`), an empty desk (`apps: []`, `:158-172`), and a stale `--if-rev` (`"0:0"`) each leave the settings and the file untouched. | `EngineRequestTests.swift:2946-2968` | same |
| line 18, changed by rules alone | Save, then `setAppRule(for: terminal, workspace: <other>)`, then save again on the frozen clock (`EngineArrangementTests.swift:20-21`): the reply has `changed: true` and the rules are back to the desk's. A third save replies `changed: false` and writes nothing. | `EngineArrangementTests.swift:276-291` | A frozen clock keeps `savedArrangements` equal (`WorkspaceState+SavedArrangements.swift:38-40`) |
| line 26, the HUD | Update `:118`, `:273` and `:290` to the exact two lines, e.g. `["Saved the arrangement of \(both) in profile trabalho", "App rules: 1 from the desk"]`, and the HUD's `\n`-joined form. `:344-345` (the empty desk) stays. | — | The exact strings |

By hand: a new manual check 18 after check 17 (Default D6). It is not part of check 16, which has lid steps and changes combinations (`docs/manual-checks.md:533-569`).
- Setup: note `koko rules`. Spotify alone in workspace 5, workspace 5 hidden, Chrome with windows in two workspaces.
- Steps: Replace Saved Arrangement and read the two-line HUD. Settings › Apps has a Spotify row with workspace 5 and the switch off, and no Chrome row. Quit Spotify, keep workspace 5 hidden, open Spotify.
- Expected: the HUD reads `Spotify opened in <workspace 5 name> (hidden)` (`WorkspaceState+AppRules.swift:46-49`), no Spotify window is visible, and ⌃⌥⌘5 shows it.
- Close: restore the noted rules with `koko rule-set`.

## 7. Docs to update

| File:line | Change |
|---|---|
| `docs/spec/cli.md:709` | `save`'s `messages` becomes two lines, with the n and m definitions and examples |
| `docs/spec/cli.md:716` | `save` is `changed: true` when the saved arrangement or the app rules changed, a dry run included. Neither moves the revision. A dry run writes no rule. |
| `docs/spec/cli.md:47` | Events row: `saveArrangement(at:)`, plus `appRulesChanged(rules:)` and a settings write for `save` |
| `docs/spec/cli.md:3, 38-39, 647, 655` | `rule-set`, `rule-remove` and the Apps page are not the only rule writers: every `arrangement save` replaces the list, sorted |
| `docs/spec/cli.md:630` | `appRules` is "in settings order": a save writes it sorted by workspace then bundle id, and a new rule from `rule-set` goes last |
| `docs/spec/cli.md:663` (or near 716) | For `save`, `--if-rev` guards the desk the rules come from, not `settings.json`. A failed settings write is only logged. |
| `docs/spec/cli.md:718` | Evidence: the new Core and Platform tests and `appRulesFromDesk` |
| `docs/spec/cli.md:788` | `changed` list of settings writers: add `arrangement save` |
| `docs/spec/menu-bar-and-login.md:73` | The HUD text becomes two lines |
| `docs/spec/menu-bar-and-login.md:110` | The Apps page: a save rewrites its rows. The replace alert: unchanged or new text, per owner question Q4 |
| `docs/spec/menu-bar-and-login.md:80, 112` | Evidence lines |
| `docs/spec/displays.md:39, 43` | A save by `koko arrangement save`, the menu or the Settings window also replaces the app rules (link windows-come-and-go). Evidence. |
| `docs/spec/windows-come-and-go.md:22, 43` | Who writes rules: the Apps page, `rule-set`, `rule-remove`, and every arrangement save (link this spec). Also: a save gives every desk app a rule, so it applies to every new window of that app (⌘N, panels), and a window that opens for a hidden workspace parks with only a HUD line. Evidence. |
| `docs/spec/windows-come-and-go.md:51-55` | Seats: once a save rules an app, "an app rule wins" (55) applies to it. Add one sentence. |
| `docs/spec/persistence-and-recovery.md:135, 159` | `appRules` order (sorted after a save) and an arrangement save as a `settings.json` writer |
| `GLOSSARY.md:75-77, 107-109` | App rule: also written by a save. Saved arrangement: a save also replaces the app rules. |
| `skills/koko/SKILL.md:60, 98` | `save` replaces the app rules. `save` can be `changed: true` from the rules alone. |
| `docs/manual-checks.md:539, 559` (check 16), `:577, 591-592` (check 17) | The two-line HUD text. In Setup, note `koko rules` and restore them at the end, because every save rewrites the real rules. |
| `docs/manual-checks.md` (new check 18) | Section 6, the hand step |

## 8. Risks and gotchas

- Reusing `ruleReply` or matching `events.first` writes nothing (`Engine+Settings.swift:79`). Emitting only `.appRulesChanged` without `takeRuleSettings` updates the core but never writes `settings.json`, so the rules vanish at the next launch.
- Computing from `state.appRules` silently resets switch flags, because it is empty or stale (`WorkspaceState.swift:74-78`).
- Without the sort, the order follows dictionary iteration and changes from run to run (`Workspace.swift:15`).
- A desk with windows but no numbered single-workspace app passes the empty-desk guard (`CommandResolver.swift:954`) and writes `[]`, removing every rule. That follows from decision 2. Under D1, an all-left-alone desk keeps its rules.
- Manual checks 16 and 17 save on the owner's real koko. After this Issue every such save rewrites the owner's global rules (`spec.md:19`).
- After a save, ⌘N in any desk app (Terminal, Finder) is ruled. If its workspace is hidden, the new window parks with only a HUD line (`WorkspaceState+AppRules.swift:46-49`). This is intended but surprising, so document it.
- ADR-0011 cites "a command does what it says, never an implicit side effect" (`docs/adr/0011-a-workspace-may-prefer-a-display.md:21`). The save writing the rules is the owner's chosen exception; record it in windows-come-and-go.md.
- A Settings-window edit can land between resolve and the events on the main actor. `rule-set` has the same race today. It is rare and recoverable, so add no code for it.
- The save on quit (arrangement-autosave Issue 01, ready-for-agent) runs in the core's `quit()` (`.scratch/arrangement-autosave/issues/01-save-arrangement-on-quit.md:14`). The function is `saveArrangement(at:)` (`WorkspaceState+SavedArrangements.swift:23`), not `saveArrangement()`. It writes no rule, so the docs should name the three saves rather than "every save".
- `SettingsWindowModelTests.swift:703` pins the replace alert text. Changing the text means changing that test, which needs the owner's choice.

## 9. Defaults taken where the Issue is silent

- **D1 (left-alone):** left-alone windows count like any member, following `spec.md:12` and `GLOSSARY.md:37-38`. Issue line 13 says the opposite. Owner question Q1.
- **D2 (message):** the line is always printed on a successful save. n = `new.count`. m = old rules whose app has no new rule. A changed workspace is not counted as removed. No plurals. `, <m> removed` is omitted when m = 0.
- **D3 (dry run):** prints the same line as a preview and writes nothing.
- **D4 (signature and place):** `appRulesFromDesk(keepingSwitchOf:)` in `WorkspaceState+AppRules.swift`, and `resolveArrangement(_:in:rules:at:)`.
- **D5 (write failure):** only logged, as for `rule-set`.
- **D6 (hand step):** a new check 18, not a step in check 16.
- **D7 (alert):** the Settings window's replace alert text stays unchanged unless the owner asks otherwise.
- **D8 (Live's bundle id):** `com.ableton.live` in the test fixture. This was not checked against a real install; the test needs only a fixed id.
