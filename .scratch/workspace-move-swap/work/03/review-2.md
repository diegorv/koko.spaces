VERDICT: APPROVED

Re-review, round 2, of the fixes `git diff fa34a41a..HEAD` (b369827c, 60a08c6b, 1eb0a055) on branch issue/03-arrows-reorder-workspaces.

## Previous findings

| # | Severity | Status | Evidence |
|---|---|---|---|
| 1 | blocker | resolved | `Engine.swift:408` now calls `renumberRuleSettings(before:)` (`Engine+Settings.swift:113-131`), which finds the first workspace whose number changed between `before` and `state` and returns without touching anything when none did (before the launch, "Already last/first", no number). It exchanges old and new in the settings' own `appRules` and `preferredDisplays` (the mapping is a bijection, so `Dictionary(uniqueKeysWithValues:)` cannot trap), writes only differing fields through `takeRuleSettings`, then sends `appRulesChanged` from the settings. In an exchange both workspaces changed, but the swap is symmetric, so picking either gives the same result. New test "a reorder handled before the launch keeps the saved rules and preferred displays" checks no `.appRules`/`.preferredDisplays` write and that the settings are unchanged. It passes only if the reorder was a no-op: had it run after the launch, the new code would have renumbered chrome to 2. The old code fails it either way. "a reorder that changes nothing keeps a rule the Settings window set while it was queued" covers the no-op with a stale core copy. EngineRequestTests 73/73 pass. |
| 2 | minor | resolved | Same change: the settings are the source, so a queued `setAppRule` is renumbered, not overwritten. "an exchange renumbers a rule the Settings window set while it was queued" checks the settings, the saved file and the core all end at `[chrome→2, spotify→1]`. The one-step lag the fix report names is real: the earlier queued `appRulesChanged` briefly hands the core the pre-reorder numbering, and the reorder's own send corrects it on the next event. It is recoverable and narrower than the finding it fixes. |
| 3 | nit | resolved | `Workspace.swift:11-12` "given at creation and changed only by a reorder"; `Event.swift:93-95` names the free-number case. |
| 4 | nit | resolved | `classify-p.md:19` describes the reorder and links "A reorder gives the workspace the next number", which exists at `docs/spec/workspaces.md:23`. A small leftover is in finding 1 below. |

## Acceptance criteria re-checked

- [met] Everything kept by number follows the workspace, written by the Engine in the same step as the event (`wroteSettings`, as `rule-set` and `prefer` do; the core only holds a copy that `appRulesChanged` overwrites): `UserSettings.appRules`, `preferredDisplays` and `variants` move from the old number to the new one, both sides of an exchange. EngineRequestTests (or the Engine's hotkey test) read `settings.json` after a reorder and after an exchange. — `Engine.swift:408` calls `renumberRuleSettings` in the same `process` step, after `writeVariantsIfChanged`. EngineRequestTests "an exchange by ⌃⌥⌘→ writes ..." and "a reorder into a free number writes ..." read the saved `UserSettings`; the latter now also checks that a rule under the free number moves to the old one (`[chrome→3, spotify→2]`). Its assertions were extended, not weakened. 73/73 pass.
- [met] `swift test`, `cd e2e && bun test && bun run typecheck` pass. — The full suite and the e2e lane are deliver's to run. The targeted files of the code the fixes change all pass: EngineRequestTests 73, EngineHotkeyTests 23, EngineRandomSequenceTests 3, EngineSettingsTests 16, ReorderWorkspaceTests 13, RandomSequenceTests 4. The typecheck passes too.

## Checks run

- Typecheck `swift build --build-tests && scripts/lint.sh` (bound 540 s): exit 0.
- `scripts/test-file.sh` (bound 300 s each), all exit 0: EngineRequestTests 73, EngineHotkeyTests 23, EngineRandomSequenceTests 3, EngineSettingsTests 16, ReorderWorkspaceTests 13, RandomSequenceTests 4.
- The runner stopped no command at its bound.
- Scope: the fixes touch only the reorder path, its comments, one test file and the as-built doc line. No test was deleted or weakened.

## Findings

1. **nit** — `docs/decisions/future-candidates/classify-p.md:19` — The as-built line names only the exchange, not the free-number case. Its last sentence, "The only workaround is to delete the workspace and recreate it", is no longer true for numbered workspaces. Fix: add "or taking it when free", and limit the workaround sentence to unnumbered workspaces or the menu.

Not checked: the owner's hand check on one or two monitors (owner-only), and the full suite and e2e lane, which deliver runs.

## Resolution

- Finding 1 (nit): fixed. `docs/decisions/future-candidates/classify-p.md:19` now says the reorder exchanges the number "or taking it when free", and the delete-and-recreate workaround sentence is limited to unnumbered workspaces.
