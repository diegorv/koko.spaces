# 11: koko rules, rule-set, rule-remove and prefer read and write app rules and preferred displays

**What to build:** An agent reads and changes the app rules ("a new window of Slack joins workspace 3") and the preferred displays ("workspace 4 prefers the AW2724HF") without the Settings window. Four commands on Issue 04's command contract: the parser, `CommandResolver`, `perform`, the reply, the exit codes, `--json`, `--dry-run` and `--if-rev`. No core Event is added: the mutations return the existing `appRulesChanged`. `state.json` and `settings.json` keep their shape.

```
koko rules
koko rule-set <bundle-id> <workspace> [--json] [--dry-run] [--if-rev <revision>]
koko rule-remove <bundle-id> [--json] [--dry-run] [--if-rev <revision>]
koko prefer <workspace> <display> [--json] [--dry-run] [--if-rev <revision>]
koko prefer <workspace> --clear [--json] [--dry-run] [--if-rev <revision>]
```

`koko rules` is a read, like `koko templates` (Issue 08):
- It takes no argument and no flag but `--help`. `--json`, `--dry-run`, `--if-rev` or an argument is a usage error (exit 2) before any connection.
- It needs neither trust nor launch. It exits 69 when koko is not running, as `ping` does, and never reads `settings.json` from disk. After `finish()` the reply is `shutting_down` (exit 4).
- It prints the Engine's live settings, pretty-printed with sorted keys and a trailing newline. This is the exact output for one rule and one preferred display:

```json
{
  "appRules" : [
    {
      "app" : "com.tinyspeck.slackmacgap",
      "workspace" : 3
    }
  ],
  "preferredDisplays" : [
    {
      "display" : "D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21#0",
      "workspace" : 4
    }
  ]
}
```

- `appRules` is in settings order (`UserSettings.appRules`), where a new rule goes last. `preferredDisplays` is sorted by workspace number. `display` is a display key (`DisplayID.key`), listed whether or not that display is connected. `workspace` is a number, also when no workspace has that number today (a rule set in the Settings window can name one).
- With no rule and no preferred display, `JSONEncoder` prints each empty list as `[`, an empty line, then two spaces and `]`. The client prints what the encoder gives and does not reformat it.

The mutations take `--json`, `--dry-run` and `--if-rev`, and no `--display` (a usage error). Their arguments:
- `<bundle-id>` is taken as typed and matched exactly, case included, as koko compares bundle ids (`BundleID` equality). An empty one, or one that contains a whitespace character, is a usage error (exit 2). Nothing else is checked: koko cannot tell whether an app with that id is installed.
- `<workspace>` is Issue 04's workspace selector (`1`...`9`, `id:<n>`, or a name matched exactly but without case). It must resolve to a numbered workspace, because a rule and a preferred display are kept by number (`AppRule.swift:1-14`, ADR-0011). Unknown: `no_such_workspace`, with Issue 04's choices. A shared name: `ambiguous`, with the `id:` selectors. A workspace with no number: `refused`, message `workspace <name> has no number` (its name as `koko state` prints it), choices empty.
- `<display>` is Issue 04's display selector (`focused`, `main`, a reading-order ordinal or a key), resolved inside the loop when the request runs. The stored value is the display's key, never the selector, so `prefer 4 1` keeps naming the same display after the main display changes. Not connected, or no display matches: `no_such_display`, with the connected keys in reading order as choices.

What each mutation does:
- `rule-set` adds the rule last for an app with none, or changes the app's rule in place, keeping its position, as the Settings window's picker does (`Engine.setAppRule`). The rule it already has: `ok: true, changed: false`, nothing written.
- `rule-remove` removes the app's rule. An app with no rule: `ok: true, changed: false`, nothing written.
- `prefer <workspace> <display>` sets that workspace number's preferred display. The same display again: `ok: true, changed: false`.
- `prefer <workspace> --clear` removes the preference. A number with none: `ok: true, changed: false`.
- `prefer` with neither a display nor `--clear`, or with both, is a usage error.

The resolver checks, in this order, and the first failing check answers:
1. No busy check (spec, Busy states). Show all, build mode, the name prompt and the Engine's prompts do not refuse a rule command, and `appRulesChanged` changes none of them.
2. `rule-set` and `prefer`: the workspace selector, then "has a number".
3. `prefer` with a display: the display selector.
4. The new list is computed from the settings in the resolver's context, not from `state.appRules`. When it equals the current one, the resolver returns no events and `wroteSettings: false`. Otherwise it returns `[.appRulesChanged(rules: <new app rules>, preferredDisplays: <new preferred displays>)]`, where the list the command does not touch is the context's as it is, and `wroteSettings: true`.

The reply:
- `changed` is true when the stored value changed, and with `--dry-run` when it would (spec, Reply: a settings write counts as a change). It comes from Issue 08's `wroteSettings` flag on `CommandResolution`, ORed into `changed` by the command layer.
- `revision` does not move, because settings are not in the read model (spec, Revision). Unless something else changed the desk meanwhile, the reply's `revision` is the one the agent passed with `--if-rev`, and the next command passes the reply's.
- `display` and `workspace` are null and `focusOnly` is false, for all three commands, `prefer` included (spec, Reply, which lists `prefer` among the commands with no display). `messages` is `[]`: the command layer adds no line and `appRulesChanged` announces nothing.
- For example, a successful `koko rule-set com.tinyspeck.slackmacgap 3 --json` prints `{"app":"0.4.0 (57)","changed":true,"display":null,"dryRun":false,"focusOnly":false,"messages":[],"ok":true,"protocol":1,"revision":"68444:13","workspace":null}`. A `rule-set` to an unnumbered workspace prints `{"app":"0.4.0 (57)","error":{"choices":[],"code":"refused","message":"workspace Scratch has no number"},"ok":false,"protocol":1,"revision":"68444:13"}` and exits 4.

What does not happen:
- No window moves and nothing is focused (spec, Implementation Decisions, Focus). A rule "never moves a window koko already tracks" (GLOSSARY "App rule"), and a preferred display is read only when a ruled app's new window opens for a hidden workspace (GLOSSARY "Preferred display"). To move open windows, the agent reads the rules and runs `send --window` (Issue 09). A `rules apply` command was rejected (cli-additions-decision.md, R8).
- Trust, ready and `--if-rev` are checked as for every mutation (Issue 02, steps 1 and 2). `--if-rev` guards only what the command resolved from the desk (that the workspace still has its number, that the display is still connected), not the settings. Two writers of the same rule are last-writer-wins, as in the Settings window (spec, Revision). `rule-remove` resolves nothing from the desk, and `--if-rev` is still checked.
- A dry run writes no settings and changes neither `engine.settings` nor `engine.state`.

**Files:** Sources/KokoCore/Command/CommandParser.swift, Sources/KokoCore/Command/CommandRequest.swift, Sources/KokoCore/Command/CommandReply.swift, Sources/KokoCore/Command/CommandResolver.swift, Sources/KokoCore/Settings/AppRule.swift, Sources/KokoCore/ReadModel/KokoCommand.swift, Sources/KokoPlatform/Engine/, Tests/KokoCoreTests/CommandParserTests.swift, Tests/KokoCoreTests/CommandResolverTests.swift, Tests/KokoCoreTests/CommandReplyTests.swift, Tests/KokoCoreTests/KokoCommandTests.swift, Tests/KokoPlatformTests/EngineRequestTests.swift, Tests/KokoPlatformTests/Support/RandomEngineRun.swift, docs/spec/cli.md, docs/spec/README.md, docs/spec/windows-come-and-go.md, docs/spec/displays.md, docs/spec/menu-bar-and-login.md, skills/koko/SKILL.md, .scratch/cli-evolution/spec.md

**File notes:** The command parser, request, reply, resolver and resolver context are from Issues 01, 04 and 08 (KokoCore; find them by type name: `CommandParser`, `CommandRequest`, `CommandReply`, `CommandResolver`, `CommandResolution`, and the context Issue 08 passes the templates in). `Sources/KokoPlatform/Engine/`: `Engine+Settings.swift`, and wherever Issues 02-08 put the request handling and the `templates` read. `.scratch/cli-evolution/spec.md`: Release gate only, see the checkboxes.

**Blocked by:** 08, 10

**Status:** resolved

**Notes:**

- Spec: `.scratch/cli-evolution/spec.md`. Read the Contract (Commands, Workspace selector, Display selector, Reply, Error codes and exit codes, Busy states, Revision, `koko rules`), Implementation Decisions (Pure parts in KokoCore, Engine request path, Displays, Focus) and Owner answers (second round). The reasons and the approved contract are in `.scratch/cli-evolution/work/cli-additions-decision.md`, sections "Settings writes and `--if-rev`", A4 and N1. The owner's yes is in `work/owner-answers-2026-11-23-cli-additions.md`, answers 1, 2 and 9.
- Line numbers are from main at a31ae1a, before Issues 01-10. Issues 01-10 add the names this Issue builds on: `CommandRequest`, `CommandReply`, `CommandParser`, `CommandResolver`, `CommandResolution` (with Issue 08's `wroteSettings`), `CommandErrorCode`, `CommandTransportResult`, the `ask` closure on `KokoCommand.run`, `Engine.perform(_:)`, the read request, the `templates` read and reply, Issue 04's `RandomEngineRun` CLI input, and the path Issue 08 ships for a settings write inside a request (`save`). Read the merged code first and use the names they shipped. Where this Issue's suggested names differ, the shipped ones win.
- Hotkeys, the focus border, the bar top inset and the accordion padding stay out of the CLI (spec, Out of Scope). So does renaming or deleting templates.
- This Issue adds no Event, so `RandomEvents.swift` and `RandomSequenceTests.swift` do not change: `appRulesChanged` already has a branch (`Tests/KokoCoreTests/Support/RandomEvents.swift:442-453`, sent after each launch, `:134-137`) and is in the exhaustive switches (`Tests/KokoCoreTests/RandomSequenceTests.swift:248`, `:459`). This Issue still edits the parser, the resolver and the `RandomEngineRun` CLI input that Issues 12-15 also edit.

What exists today:
- `Engine.setAppRule(for:workspace:)` (`Sources/KokoPlatform/Engine/Engine+Settings.swift:48-66`) and `Engine.setPreferredDisplay(_:forWorkspace:)` (`:68-77`) are what the Settings window calls (`Sources/KokoSpaces/SettingsWindowView.swift:219`, `:228`, `:261`, `:275`). They cannot serve a request as they are:
  - they return nothing and silently ignore a number outside `AppRule.numbers` (`:55`, `:73`);
  - they have no dry run;
  - they hand the lists to the core through `sendAppRules()` (`:79-82`), a fire-and-forget `send(.appRulesChanged(...))` that queues the event behind the request, so the reply would come before the core had the new lists.
- `settings` is the Engine's copy (`Sources/KokoPlatform/Engine/Engine.swift:52-56`). `writeSettings(_:)` (`Engine+Settings.swift:108-117`) chains a `Task` on `settingsWriting` (`Engine.swift:113-115`) that calls the injected `saveSettings` with the fields to write. `quit()` waits for it (`Engine.swift:221`). The fields are `SettingsField.appRules` and `.preferredDisplays` (`Sources/KokoPlatform/Settings/SettingsField.swift:16-19`).
- `Event.appRulesChanged(rules:preferredDisplays:)` (`Sources/KokoCore/Events/Event.swift:54-56`) sets `state.appRules` and `state.preferredDisplays` and returns no effect (`Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:103-106`). Both are transient and never saved in `state.json` (`Sources/KokoCore/Workspace/WorkspaceState.swift:69-76`, `:121-130`). A launch clears them (`Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:57-59`), and the Engine sends the settings' lists right behind `launched` (`Sources/KokoPlatform/Engine/Engine+Launch.swift:30-35`).
- The core reads the rules only for a new window: `ruledWorkspace(of:openedOn:)` (`Sources/KokoCore/Workspace/WorkspaceState+AppRules.swift:8-15`) needs a workspace with the rule's number, and `followAppRules` (`:44-79`) reads the preferred display (`:49-51`). A rule to a number no workspace has does nothing until a workspace gets that number.
- `AppRule.numbers` is `1...9` (`AppRule.swift:13-14`). The decoder drops a rule with an empty bundle id, a number outside 1-9, or a second rule for the same app (`:16-26`). Preferred displays are kept in `settings.json` as `{"<number>": "<key>"}` (read at `Sources/KokoCore/Settings/UserSettings+Codable.swift:42-53`, written at `:66-68`).
- `BundleID` encodes as its raw string (`Sources/KokoCore/Workspace/BundleID.swift:10-21`), so `AppRule` already encodes as `{"app": ..., "workspace": ...}`. `DisplayID` encodes as an object (`Sources/KokoCore/Displays/DisplayID.swift:4-6`), so the listing needs its own entry with `display` as a key string.
- `koko state` prints each window's bundle id as `windows[].bundleId` (`Sources/KokoCore/ReadModel/ReadModel.swift:54`, `:180`). That is where an agent finds the id of an open app.
- The Settings window lists the rules in settings order and offers every number from 1 to 9, also one no workspace has ("Workspace 5"), for both rules and preferred displays (`Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift:220-240`). It draws from `engine.settings` (`SettingsWindowView.swift:25-35`), and `Engine` is `@Observable` (`Engine.swift:22`), so an open Settings window shows a change made from the CLI at once.

How to build it:
- One pure update for the rule list. Move the part of `setAppRule` that builds the new list (`Engine+Settings.swift:54-63`: a new app goes last, a ruled app changes in place, nil removes) into KokoCore, for example `static func AppRule.rules(_ rules: [AppRule], setting app: BundleID, to workspace: Int?) -> [AppRule]` in `AppRule.swift`. `Engine.setAppRule` keeps its number guard, `writeSettings([.appRules])` and `sendAppRules()`, and calls the new function. The resolver calls it too, so the order rule lives in one place. This is a refactor under the existing `EngineSettingsTests`, which stay green unchanged. The preferred-display update is one dictionary assignment and needs no shared function.
- The context. Issue 08 passes the templates to the resolver in a small context value built inside the main-actor `resolve` closure from the Engine (KokoCore must not see the Engine, SW-14). Add the Engine's `settings.appRules` and `settings.preferredDisplays` to it. The resolver computes from these, not from `state.appRules`: the Engine's settings are the source of truth, and the state's copy follows them one event later.
- The resolver (KokoCore, pure). Add the three request cases and their checks as in What to build. Put the "has a number" check next to Issue 04's workspace selector, so `rule-set` and `prefer` share it. It returns the events, no messages, and `CommandResolution(display: nil, focusOnly: false, workspace: nil, wroteSettings: <changed>)`.
- The settings write. On a real run only, inside the same loop turn and before the reply, set `engine.settings.appRules` and `engine.settings.preferredDisplays` to the lists the resolved `appRulesChanged` carries, and call `writeSettings` with the fields that changed: `[.appRules]` for `rule-set` and `rule-remove`, `[.preferredDisplays]` for `prefer`. Write nothing when the resolver returned no events. Issue 08's `save` needed the same thing (a settings write on a real run only, inside the loop turn), so use the mechanism it shipped. If it put the write in the `resolve` closure behind `!isDryRun`, do the same here. That is safe because once `resolve` succeeds nothing can refuse the request (Issue 02, steps 3-5). A suggested helper in `Engine+Settings.swift`: `func takeRuleSettings(rules: [AppRule], preferredDisplays: [Int: DisplayID])`, which assigns the lists and writes only the fields that differ.
- The events. The request's events are the resolver's `[.appRulesChanged(...)]`. A real run sends them through the same step as `process(_:)` (Issue 02), so `state.appRules` and `state.preferredDisplays` hold the new lists when the reply returns. A dry run handles the event on its copy and leaves the state alone. Do not call `sendAppRules()` from the request path: that queues a second event behind the request.
- The reply does not wait for `settings.json` to land, as for `save` and the Settings window: `writeSettings` is not awaited, and `koko rules` reads `engine.settings`, which already holds the change. `quit()` waits for the write.
- `state.json` is written on a real run that changes the lists, with the same bytes. `runtimeStateChange(to:)` compares `persistedPart` (`Sources/KokoCore/RuntimeState/RuntimeStateChange.swift:16-33`), which does not clear `appRules` or `preferredDisplays`, and `WorkspaceState`'s synthesized `==` includes them, so `appRulesChanged` counts as `.other` and `persist` awaits a state write (`Sources/KokoPlatform/Engine/Engine+RuntimeState.swift:39-43`). The Settings window's setters cause the same write today. This Issue does not change that, and no test should assert that `state.json` is untouched. The revision does not move, because the read model does not show the rules.
- `koko rules` goes through Issue 02's read request, like `koko templates`. The read closure runs on the main actor between events and builds the listing from `engine.settings`, so a rule set by a request just before it is in the output.
- The wire, following Issue 08's `templates`:
  - `CommandRequest` gains `rules`, encoded `{"command":"rules","protocol":1}`, and `ruleSet` (bundle id, raw workspace selector), `ruleRemove` (bundle id) and `prefer` (raw workspace selector, and a raw display selector or nil for `--clear`), each with Issue 04's `dryRun` and `ifRevision`. The selectors are resolved in the app, never in the client.
  - `CommandReply` gains a `rules` success shape: `app`, `ok: true`, `protocol` and `rules`, with no ping or mutation keys. The exact line is `{"app":"0.4.0 (57)","ok":true,"protocol":1,"rules":{"appRules":[{"app":"com.tinyspeck.slackmacgap","workspace":3}],"preferredDisplays":[{"display":"D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21#0","workspace":4}]}}`.
  - The `rules` value is one small `Codable`, `Equatable` struct in KokoCore, for example `RulesListing { appRules: [AppRule]; preferredDisplays: [PreferredDisplayEntry] }` with `PreferredDisplayEntry { display: String; workspace: Int }`, built by a pure `init(appRules: [AppRule], preferredDisplays: [Int: DisplayID])` that sorts by number.
  - The client prints only the `rules` object, encoded with `JSONEncoder` and `[.prettyPrinted, .sortedKeys]`, plus `"\n"`, as Issue 03 prints `state` and Issue 08 prints `templates`. A successful run prints nothing on stderr.
- Usage messages: follow the wording style Issue 04 shipped for its usage errors (`koko: <message>` on stderr, and the command's help after it if Issue 04 prints it). Suggested texts: "rule-set needs a bundle id and a workspace", "rule-remove needs a bundle id", "a bundle id cannot be empty or contain spaces", "prefer needs a display or --clear", "prefer takes a display or --clear, not both", "rules takes no arguments".
- A known gap, not handled: when the Settings window changes a rule while a CLI rule request is already queued, the window's `appRulesChanged` (carrying its lists from before the request) is handled after the request, and `state.appRules` misses the CLI's change until the next rule change or launch. `settings` and `settings.json` hold both changes. It needs a click in the window and a request in the same loop moment, it moves no window, and the next change repairs it. Do not add code for it.

Random sequences:
- `RandomEngineRun` (`Tests/KokoPlatformTests/Support/RandomEngineRun.swift`) drives the Engine only through its entry points (`:5-11`). Extend Issue 04's CLI input (the one that sends requests through `engine.perform`) with `rule-set` (a bundle id of one of the run's fake apps, or one no app has; a workspace selector that is a number a workspace has, a number none has, or an `id:`), `rule-remove`, and `prefer` (a number selector with a random display selector, a key that is not connected, or `--clear`), sometimes with `--dry-run`. Add no input of its own.
- Add to its `check(_:)` (`:663`), after the drain: `engine.state.appRules == engine.settings.appRules` and `engine.state.preferredDisplays == engine.settings.preferredDisplays`. The run builds its Engine with the default settings (`:154-158`), so both copies start empty. A launch clears the core's copy and the Engine sends the settings' lists right behind it, a real rule request changes both in one loop turn, a dry run or a refusal changes neither, and the run has no Settings window input, so the two are equal after every drain.
- `appRulesChanged` changes only the two transient fields, so the invariants (`Invariant.swift`) are unaffected; the existing invariant check after each step still covers it.

Docs:
- `docs/spec/cli.md` gains the four commands: the arguments, the selectors, the refusals with their codes and messages, `changed` from the stored value with the revision not moving, `display` null, the `koko rules` shape (with the exact example), and the note that a rule moves no open window, so the agent moves open ones with `send --window`. Its command index gains four rows (Event: none for `rules`, `appRulesChanged` for the other three; their error codes; Issue 11). Add evidence lines naming the tests below. Its counts in `docs/spec/README.md` follow the new behaviours.
- `docs/spec/windows-come-and-go.md`, "A ruled app's new window opens in its workspace" (`:15`), gains one sentence: `koko rule-set` and `koko rule-remove` change the same rules, for numbered workspaces only, and `koko rules` prints them, with a link to `cli.md`.
- `docs/spec/displays.md`, "A hidden workspace may prefer a display" (`:65`), gains one sentence: `koko prefer` sets or clears it by display key, and `koko rules` prints it, with a link to `cli.md`.
- `docs/spec/menu-bar-and-login.md`, "Settings… opens the Settings window" (`:98`), gains one sentence: the Apps and Displays pages show a change made with the CLI at once, because they draw from the Engine's settings.

**Test first:**
- `CommandParserTests."rule-set, rule-remove and prefer take their arguments and the mutation flags"` (`@Test(arguments:)`: `rule-set com.tinyspeck.slackmacgap 3`, `rule-set com.google.Chrome Mail --dry-run --json`, `rule-remove com.google.Chrome --if-rev 68444:13`, `prefer 4 <AW key>` with the key as one argv element holding the `#`, `prefer 4 2 --json`, `prefer id:9 --clear --dry-run`, and flags before and after one another; each gives the expected `CommandRequest`)
- `CommandParserTests."a missing or extra argument, a blank or spaced bundle id, prefer with both or neither of a display and --clear, --display, and any flag or argument on rules are usage errors"` (`@Test(arguments:)`: `rule-set com.google.Chrome`, `rule-set "" 3`, `rule-set "com.google Chrome" 3`, `rule-set com.google.Chrome 3 4`, `rule-remove`, `prefer 4`, `prefer 4 main --clear`, `rule-set com.google.Chrome 3 --display main`, `rules --json`, `rules --dry-run`, `rules extra`; each exits 2 and the transport closure is never called)
- `CommandResolverTests."rule-set resolves a numbered workspace to the new rules and stores its number"` (a state launched on `Fixtures.arrangementA`, so workspaces 1 and 2, plus workspace 3 named "Mail" added with Issue 07's `createWorkspace`; context rules `[com.spotify.client → 5, com.apple.Terminal → 1]`, context preferred displays `[4: externalID]`. `rule-set com.tinyspeck.slackmacgap 3`, `... Mail` and `... id:<Mail's id>` each give `[.appRulesChanged(rules: [spotify → 5, terminal → 1, slack → 3], preferredDisplays: [4: externalID])]` with `wroteSettings: true`, `display: nil`, `focusOnly: false`. `rule-set com.spotify.client 2` gives `[spotify → 2, terminal → 1]`: changed in place, still first)
- `CommandResolverTests."rule-set with the rule it already has gives no events and wroteSettings false"`
- `CommandResolverTests."rule-set and prefer refuse an unnumbered workspace, an unknown one and a shared name"` (`@Test(arguments:)`: with numbers 1-9 taken through `createWorkspace` and one more created as "Scratch", which gets no number, `Scratch` gives `refused` with "workspace Scratch has no number" and no choices; with only 1, 2 and 3, `7` gives `no_such_workspace` with `["1","2","3"]`; two workspaces named "Web" give `ambiguous` with their `id:` selectors)
- `CommandResolverTests."rule-remove drops the app's rule, and an app with no rule gives no events"`
- `CommandResolverTests."prefer stores the key of the display named and refuses one that is not connected"` (`@Test(arguments:)` on fixture A with the keyboard on the AW2724HF, each row `prefer 2 <display>`: `focused`, `2` and the AW's key give `preferredDisplays: [2: externalID]`; `main` and `1` give `[2: macBookID]`; the context rules pass through unchanged. A key of a display fixture A lacks, `3`, `0` and a malformed key give `no_such_display` with the two connected keys in reading order)
- `CommandResolverTests."prefer --clear removes the preference, and a number with none or the same display again gives no events"`
- `CommandResolverTests."the rule commands resolve during show all, in build mode and with the name prompt open"` (the same events as in the normal view)
- `CommandResolverTests."the rule commands compute from the settings in the context, not from the state's copy"` (`state.appRules` holds `[chrome → 1]`, the context holds `[]`: `rule-set com.google.Chrome 1` gives `[chrome → 1]` with `wroteSettings: true`)
- `EngineRequestTests."rule-set writes the app rules once and the core has them when the reply returns"` (an Engine from fakes on `OwnerDisplays.arrangementA`, trusted and launched, so workspaces 1 and 2 exist, with a `saveSettings` closure that logs each call's settings and fields. `EngineSettingsTests` logs only the settings, in `SavedSettings` (`Tests/KokoPlatformTests/EngineSettingsTests.swift:13-29`); keep the fields too, so the test can tell `[.appRules]` from `[.preferredDisplays]`. After `perform` of `rule-set com.google.Chrome 2`: `ok`, `changed: true`, `display` and `workspace` nil, `messages == []`, the revision equal to the one before; `engine.state.appRules` and `engine.settings.appRules` are `[chrome → 2]` when the reply returns; after `await engine.settingsWriting?.value` the log has one call, with the fields `[.appRules]`; `FakeWindowSystem.calls` gained nothing)
- `EngineRequestTests."a dry-run rule-set or prefer replies changed true and writes and changes nothing"` (`@Test(arguments:)`: the save log stays empty, `engine.settings`, `engine.state.appRules` and `engine.state.preferredDisplays` are unchanged, the revision does not move)
- `EngineRequestTests."prefer --clear and rule-remove write their own field once, and a no-op writes nothing"` (settings start with `[chrome → 2]` and `[2: externalID]`. `prefer 2 --clear` logs `[.preferredDisplays]` and replies `changed: true`; `rule-remove com.google.Chrome` logs `[.appRules]`; the same two again reply `changed: false` and log nothing)
- `EngineRequestTests."prefer stores the key of the display it resolved"` (keyboard on the AW2724HF, `prefer 1 focused`: `engine.settings.preferredDisplays == [1: externalID]`, and `engine.state.preferredDisplays` the same, when the reply returns)
- `EngineRequestTests."a rule set from the CLI sends the app's next new window to its workspace"` (copy the setup of `EngineSettingsTests."the next observation uses the rules set, and a rule removed no longer applies"`, `:150-199`, with `rule-set com.google.Chrome 2` through `perform` in place of `setAppRule`: a new Chrome window opening on the MacBook joins workspace 2)
- `EngineRequestTests."rule-set with a stale if-revision is refused and writes nothing"` (`revision_conflict` naming the current revision, the save log empty, `engine.settings` unchanged)
- `EngineRequestTests."koko rules reads the live settings before launch and while untrusted, and after finish gives no value"` (an Engine started with `FakeTrustSource(initial: false)`, so the loop runs and nothing launches, whose `settings` hold two rules and two preferred displays: the read gives the listing with the rules in order and the displays by number; after `finish()` the read returns nil, which the server answers with `shutting_down`)
- `CommandReplyTests."a rules reply encodes as one sorted line"` (the exact line from Notes; it decodes back to an equal value)
- `CommandReplyTests."the rules listing keeps rule order and sorts preferred displays by number"` (`[4: externalID, 2: macBookID]` gives `[{display: <MacBook key>, workspace: 2}, {display: <AW key>, workspace: 4}]`; the rules keep their given order)
- `KokoCommandTests."rules prints the live app rules and preferred displays"` (`@Test(arguments:)`: the exact string from What to build from a fake `ask` reply, stderr empty, exit 0; with no rule and no preferred display, the encoder's empty-list form; a `.notRunning` transport result exits 69 with the not-running message Issue 01 shipped)

Changes to existing tests: none. `EngineSettingsTests` must pass unchanged after `setAppRule` calls the shared list function.

Multiple displays: only `prefer` depends on the displays, through Issue 04's display selector and the stored key. It is core-tested on fixture A (each selector, and the not-connected cases) and Engine-tested on `OwnerDisplays.arrangementA`. Arrangement B and the lid closed are not tested. The stored key does not change with the arrangement, but an ordinal does: `1` is the MacBook in arrangement A and the AW2724HF in B, so the docs and the skill tell agents to pass the key. A preferred display that is not connected keeps its key and is listed by `koko rules`; the core ignores it until it is connected (`displays.md`, "A hidden workspace may prefer a display").

If the build gets too big: split off `koko rules` (the read, the wire shape, the client output, the `CommandReplyTests` and `KokoCommandTests` cases and the read's `EngineRequestTests` case) as 11a, and leave the three mutations as 11b, blocked by 11a. Each half updates `docs/spec/cli.md` and the skill for its own commands.

- [x] Test first: every case named in Test first fails before the change and passes after.
- [x] Guard (passes before and after): `EngineSettingsTests` (including "a new app's rule goes last, a ruled app's changes in place, and nil removes it, each written", "a rule to a number outside 1 to 9 changes and writes nothing", "a preferred display is set and cleared, each written" and "the next observation uses the rules set, and a rule removed no longer applies"), `AppRulesTests`, `SettingsWindowModelTests`, `SettingsCodecTests` and `UserSettingsTests` pass unchanged. The Settings window still calls `setAppRule` and `setPreferredDisplay`.
- [x] `RandomEngineRun`'s CLI input sends `rule-set`, `rule-remove` and `prefer` requests, its check holds `state.appRules == settings.appRules` and the same for the preferred displays after each drain, and `EngineRandomSequenceTests` passes for its seeds. `RandomSequenceTests` passes unchanged.
- [x] `docs/spec/cli.md` gains the four commands, their refusals, the `koko rules` shape and the "a rule moves no open window" note, and its command index gains their rows. `docs/spec/windows-come-and-go.md`, `docs/spec/displays.md` and `docs/spec/menu-bar-and-login.md` each gain the sentence and link listed in Notes.
- [x] `skills/koko/SKILL.md` gains, in plain words: read `koko rules` before writing a rule, and again to verify; a rule and a preferred display are kept by workspace number, so an unnumbered workspace cannot have one; a rule affects only the app's new windows, so move its open windows with `send --window` (their keys are those of the windows whose `bundleId` matches in `koko state`); the bundle id of an open app is `windows[].bundleId` in `koko state`, and of a closed app the output of `osascript -e 'id of app "Name"'`, matched exactly, case included; pass `prefer` the display key, not an ordinal; a rule command answers `changed: true` without moving the revision. Add `rules` to the skill's list of commands that always print JSON and take no `--json`.
- [x] The spec's Release gate (`.scratch/cli-evolution/spec.md`, section Release gate) gains Issue 11's commands. Item 8 gains, before its sentence "Each of Issues 11-15 adds its commands to this item": "`rules`, `rule-set`, `rule-remove` and `prefer` (Issue 11): `koko rule-set <bundle id of an app the check launched> <n>` shows on the Settings window's Apps page at once, and that app's next new window opens in workspace n; `koko prefer <n> '<key>'` shows on the Displays page; `koko rules` prints both; a `--dry-run` of each leaves `settings.json` byte for byte as it was (`cmp`)." The paragraph before item 1 already names the commands of Issues 11-13 among those that write `settings.json`. Change nothing else in spec.md.
- [x] The typecheck check and the full suite pass.

## Comments

### Open points for the owner

Written when this Issue was detailed (2026-11-23). Neither blocks the build: each states the default the Issue takes.

1. **A number no workspace has.** The approved contract resolves `<workspace>` through Issue 04's selector, so `koko rule-set <app> 5` with no workspace 5 is `no_such_workspace`. The Settings window allows a rule or a preferred display for any number from 1 to 9, also one no workspace has ("Workspace 5", `SettingsWindowModel.swift:223-240`), and the core applies such a rule once a workspace gets the number. Default taken: keep the approved contract, so an agent never stores a rule that does nothing today. The alternative is to read `1`...`9` as a number even when no workspace has it, for these two commands only. `rule-set` and `prefer` would then read their selector differently from every other command.
2. **`display` in a `prefer` reply.** The spec's Reply rule gives `display: null` for `prefer`, and this Issue keeps it. An agent that typed `focused` or `1` learns the stored key only from `koko rules`. The alternative is `display` = the key stored by `prefer <workspace> <display>` (null for `--clear`). That changes one sentence of spec.md's Reply section and one test expectation here.

### Proposed spec.md edits

For the spec's owner, not for the relay agent, which changes only the Release gate. Neither changes the contract.

- Implementation Decisions, `CommandResolver` (`spec.md:224`): "a small context (templates)" becomes "a small context (templates, app rules and preferred displays)".
- Error codes and exit codes, exit 2 (`spec.md:140`): "blank name, " becomes "blank name or bundle id, ".

- Applied: the spec.md edits proposed above are already in spec.md (2026-11-23). Do not apply them again.

### Delivered (2026-11-23)

Branch `issue/11-koko-rules-rule-set-rule-remove-and-prefer`. Added `koko rules`, `rule-set`, `rule-remove` and `prefer`, reading and writing app rules and preferred displays through the core, with docs, skill and release-gate updates. Fix round: the core now refuses a rule command with a blank bundle id (9c7d054). Tests: full suite (`swift test`) at 9c7d054 passed, exit=0, 385 tests in 44 suites and 1070 tests in 79 suites, 0 failures. Reviews: round 1 APPROVED, round 2 APPROVED (one non-blocking docs nit, left open).
