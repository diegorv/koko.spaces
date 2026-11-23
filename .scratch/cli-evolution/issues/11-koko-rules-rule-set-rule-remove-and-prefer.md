# 11: koko rules, rule-set, rule-remove and prefer read and write app rules and preferred displays

**What to build:** An agent reads and changes the app rules ("a new window of Slack joins workspace 3") and the preferred displays ("workspace 4 prefers the AW2724HF") without the Settings window. Four commands on Issue 04's command contract: the parser, `CommandResolver`, `perform`, the reply, the exit codes, `--json`, `--dry-run` and `--if-rev`. No core Event is added, and `state.json` and `settings.json` keep their shape.

```
koko rules
koko rule-set <bundle-id> <workspace>
koko rule-remove <bundle-id>
koko prefer <workspace> <display>
koko prefer <workspace> --clear
```

`koko rules` is a read. It takes no `--json` (a usage error), needs neither trust nor launch, and exits 69 when koko is not running. It prints, pretty-printed with sorted keys and a trailing newline, the Engine's live settings, not the file:

```json
{
  "appRules" : [ { "app" : "com.tinyspeck.slackmacgap", "workspace" : 3 } ],
  "preferredDisplays" : [ { "display" : "37D8832A-2D66-02CA-B9F7-8F30A301B230#0", "workspace" : 4 } ]
}
```

`appRules` is in rule order. `preferredDisplays` is sorted by workspace number, with `display` a display key, listed whether or not that display is connected.

The mutations:
- `<bundle-id>` is taken as typed. A blank one, or one with whitespace, is a usage error (exit 2).
- `<workspace>` is Issue 04's workspace selector. It must resolve to a numbered workspace, because rules and preferred displays are kept by number (`AppRule.swift:4-14`, ADR-0011). Unknown: `no_such_workspace` with choices. Unnumbered: `refused` with "workspace <name> has no number".
- `<display>` is Issue 04's display selector, resolved to a key when the request runs, and that key is stored. Not connected: `no_such_display`.
- `rule-set` adds the rule last, or changes the app's rule in place. The same value again is `ok: true, changed: false`.
- `rule-remove` for an app with no rule is `ok: true, changed: false`.
- `prefer --clear` removes the preference. `prefer` with neither a display nor `--clear`, or with both, is a usage error.
- The reply: `changed` is true when the stored value changed (spec, Reply: a settings write counts), through Issue 08's `wroteSettings` flag. `display` and `workspace` are null. `revision` does not move, because settings are not in the read model (spec, Revision).
- No window moves and nothing is focused. A rule "never moves a window koko already tracks" (GLOSSARY "App rule"). To move open windows, the agent reads the rules and runs `send --window` (Issue 09).
- Trust and ready are checked, as for every mutation.

**Files:** the command parser, request, reply and resolver from Issues 01, 04 and 08 (KokoCore, find them by type name), Sources/KokoPlatform/Engine/Engine+Settings.swift, Sources/KokoPlatform/Engine/ (wherever Issues 02-08 put the request handling), Sources/KokoCore/ReadModel/KokoCommand.swift, Tests/KokoCoreTests/CommandParserTests.swift, Tests/KokoCoreTests/CommandResolverTests.swift, Tests/KokoCoreTests/CommandReplyTests.swift, Tests/KokoCoreTests/KokoCommandTests.swift, Tests/KokoPlatformTests/EngineRequestTests.swift, Tests/KokoPlatformTests/Support/RandomEngineRun.swift, docs/spec/cli.md, skills/koko/SKILL.md, GLOSSARY.md (only if a term changes)

**Blocked by:** 08, 10

**Status:** ready-for-agent

**Notes:**

- Spec: `.scratch/cli-evolution/spec.md`, sections Contract (Commands, the selectors, Reply, Revision, exit codes) and Owner answers (second round). The reasons and the full contract are in `.scratch/cli-evolution/work/cli-additions-decision.md`, item N1, and the owner's yes in `work/owner-answers-2026-11-23-cli-additions.md` (answers 1, 2 and 9).
- Line numbers are from main at 85141a6, before Issues 01-10. Find the code by the names given if it moved.
- Hotkeys, the focus border, the bar top inset and the accordion padding stay out (spec, Out of Scope).

What exists today:
- `Engine.setAppRule(for:workspace:)` (`Sources/KokoPlatform/Engine/Engine+Settings.swift:53`) and `Engine.setPreferredDisplay(_:forWorkspace:)` (`:72`) are what the Settings window calls. They cannot be called as they are, for three reasons: they return nothing and silently ignore a number outside `AppRule.numbers`; they have no dry run; and they hand the rules to the core through `sendAppRules()` (`:80-82`), a fire-and-forget `send(.appRulesChanged(...))` that queues the event behind the request, so the reply would come before the core had the new rules.
- `Event.appRulesChanged(rules:preferredDisplays:)` (`Sources/KokoCore/Events/Event.swift:56`) is how the core learns the rules.

How to build it:
- Validate in the resolver, so the setters' silent guards are never reached.
- Compute the new `appRules` and `preferredDisplays` in the resolver from the current settings (passed in the resolver's context, as Issue 08 passes the templates), and return `[.appRulesChanged(rules:preferredDisplays:)]` as the request's events. The core then has the new rules before the reply, and a dry run handles the event on its copy (Issue 02).
- Write the settings on a real run only, through the path Issue 08 ships for `save` inside a request (`writeSettings([.appRules])` or `writeSettings([.preferredDisplays])`), with `wroteSettings` set when the value changed.
- The Settings window keeps calling the existing setters. Move the shared update into one function if the two paths would otherwise copy each other.
- `koko rules` is a read through Issue 02's read request, like `koko templates` (Issue 08). The wire gains a `rules` request and a `rules` success shape; the client prints only the object.
- Extend Issue 04's `RandomEngineRun` CLI input with `rule-set`, `rule-remove` and `prefer` requests. Add no input of its own.

**Test first:**
- `CommandParserTests."rules takes nothing, and rule-set, rule-remove and prefer take their arguments and the mutation flags"` (a blank or spaced bundle id, a missing argument, `prefer` with both or neither of a display and `--clear`, and `rules --json` are usage errors, and the transport closure is never called)
- `CommandResolverTests."rule-set needs a numbered workspace and gives the new rules"` (fixture A: `3` resolves; an unnumbered workspace is `refused`; an unknown one is `no_such_workspace` with choices; the same rule again gives no events)
- `CommandResolverTests."prefer stores the display key and refuses a display that is not connected"`
- `EngineRequestTests."rule-set writes the rules once and the core has them when the reply returns"` (Engine from fakes: `FakeSettings` gets one `.appRules` write, `state.appRules` holds the rule before the reply, `changed: true`, the revision does not move; a dry run writes nothing and replies `changed: true`)
- `EngineRequestTests."prefer --clear removes the preference and rule-remove of an app with no rule changes nothing"`
- `KokoCommandTests."rules prints the live app rules and preferred displays"` (exact string from a fake `ask` reply)
- `CommandReplyTests."a rules reply encodes as one sorted line"`

- [ ] Test first: every case above fails before the change and passes after.
- [ ] Guard (passes before and after): the Settings window's existing tests for app rules and preferred displays pass unchanged.
- [ ] `docs/spec/cli.md` gains the four commands, their refusals and the "a rule moves no open window" note, and its command index gains their rows.
- [ ] `skills/koko/SKILL.md` gains: read `koko rules` before writing one; a rule affects only new windows, so move open ones with `send --window`; find a closed app's bundle id with `osascript -e 'id of app "Name"'`.
- [ ] The spec's Release gate item 8 gains these commands.
- [ ] The typecheck check and the full suite pass.

## Comments
