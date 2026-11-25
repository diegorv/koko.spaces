# Issue 03 discovery: deleting a workspace removes its rules and preferred display

Repeats workspace-move-swap Issues 03-04 (`.scratch/workspace-move-swap/work/03`, `work/04`): the Engine makes the settings' rules and preferred displays follow a number change after the event (`renumberRuleSettings`, `AppRule.renumbered`). A delete is the number going to nil. Only the differences are listed.

## Files that change

- `Sources/KokoPlatform/Engine/Engine+Settings.swift:113-131` (`renumberRuleSettings(before:)`): a workspace that is gone after the event counts as its number going to nil, so `AppRule.renumbered(from: n, to: nil)` drops n's rules and preferred display, writes them (`takeRuleSettings`) and hands them to the core (`sendAppRules`, so `appRulesChanged` brings the core's copy along).
- `Sources/KokoPlatform/Engine/Engine.swift:404-410` (`process`): `.delete` joins `.reorderWorkspace, .renumberWorkspace`. This is the one step every path goes through (CLI, the menu alert's `engine.send(.delete…)`, the build panel). A core delete that refuses leaves the workspace, so nothing is removed.
- Variants: `writeVariantsIfChanged` (`Engine+Variants.swift:11`) already rebuilds `settings.variants` from the workspaces by number, so the deleted number's entry is dropped. I only add a test for it.
- `Sources/KokoCore/Command/CommandResolver.swift:420-455` (`resolveDelete`): takes `rules:` and `preferredDisplays:` (the Engine's settings, as `resolveRuleSet` does). After the alert's line it adds one message per rule on the number, "removed rule <bundle id> → <n>", in settings order, then "removed preferred display <display name> for <n>". The display is named by `displayName(_:in:)`, which falls back to the key when the display is not connected. `wroteSettings` is true when anything is removed.
- `Sources/KokoPlatform/Engine/Engine+ReadModel.swift:77-80`: passes `self.settings.appRules` and `self.settings.preferredDisplays`.
- Tests: `CommandResolverTests` (the delete call sites at :528, :949, :964, :980, :1911, plus a new removed-lines test), `EngineRequestTests` (a new delete test that reads `settings.json`, a dry run, and then `koko new` takes 3 with no rule). The setup of `an unnumbered workspace renumbered into a freed number drops the rule and preference left on it` (:2386) relies on delete keeping the rules. It now puts the leftovers on the freed number itself, through `setAppRule`/`setPreferredDisplay`, so the renumber rule it guards keeps its test.
- Docs: `docs/spec/cli.md` (`koko delete` :336, `rule-set`/`prefer` :602 "kept by number"), `docs/spec/windows-come-and-go.md:19-28` (rules by number, "a rule naming a number no workspace has"), ADR-0011 (a consequence), `skills/koko/SKILL.md:75`.

## Plan

1. Red: a `CommandResolverTests` test for the delete messages (a rule on the number, a rule on another number, a preference on a connected and on a disconnected display). Green in `resolveDelete` and the Engine call site.
2. Red: `EngineRequestTests`, a real `koko delete 3` on a ruled engine. `saved.all.last` has no rule, no preference and no variants entry for 3, `engine.state.appRules` matches, and the reply messages list the removals. Then `koko new` gives a workspace 3, and neither the settings nor the core have a rule for it. A dry run lists the same lines and `saved.fields == []`. Green in `Engine.process` and `renumberRuleSettings`.
3. Fix the renumber test's setup, then the docs.

## Prior-art tests

`EngineRequestTests.renumberingEngine`, `rulingEngine`, `SavedSettings`, and `koko renumber exchanges the numbers and writes the rules, preferred displays and variants of both` (the settings-reading shape). `CommandResolverTests."a delete names the workspace the windows move to"` (:975).

## Risks

- The menu alert does not list what is removed: the criteria ask only for the reply. The HUD shows nothing new.
- The removal happens on the Engine's settings after the core's delete, in the same `process` step. The reply waits for the state write, not for `settings.json`, as for the rule commands.

## Defaults taken

- Message order: the alert's line first, then the rules in settings order, then the preferred display. The arrow is "→" (U+2192), as written in the Issue.
- Deleting a workspace with no number removes nothing and adds no line.
