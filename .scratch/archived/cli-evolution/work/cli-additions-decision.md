# CLI additions for agent customization: decision

Status: applied. The owner said yes to every question on 2026-11-23 ([owner-answers-2026-11-23-cli-additions.md](owner-answers-2026-11-23-cli-additions.md)). A1-A6 are in [spec.md](../spec.md) and Issues 03, 08 and 10, and N1-N5 are Issues 11-15. Line numbers below are from cf683a6; the Issues cite the current ones.

Date: 2026-11-23. Inputs: [aerospace-cli-comparison.md](aerospace-cli-comparison.md) (its 13 ranked gaps, smaller items and open questions), [spec.md](../spec.md), Issues 01-10 in [`issues/`](../issues/), [owner-answers-2026-11-23.md](owner-answers-2026-11-23.md), [restructure-review.md](restructure-review.md), and the code on main at cf683a6. Every claim a verdict rests on was re-checked in the code; the paths are cited inline. Nothing here is built, and this document edits neither spec.md nor any Issue: each section ends with the edits it implies.

The question is the owner's: after cli-evolution, can an agent customize and automate workspaces, variants, templates, zones and arrangements from the command line? The answer today is that it can apply what a person built, and cannot read or author it. This document decides what to add.

Summary of the decision:

- **Two additions need no owner decision** and go into Issues 03 and 08 before they are built: `koko state` shows every variant's zones and seated apps, and `koko templates` prints each template's zones. Both are reads, reopen no exclusion, and are the cheapest moment to set a shape that later commands depend on.
- **Five new Issues (11-15) are proposed after Issue 10**, each waiting for an owner yes: app rules and preferred displays, variant add/rename/delete, seats for apps with no window, focus by key, and move-workspace.
- **Issues 01-10 keep their order and their blockers.** The new Issues come after 10 and each updates `docs/spec/cli.md` and the skill itself.

## Decision table

Sizes: S (a resolver plus existing code), M (a new core event or read shape), L (new protocol behaviour). "Yes needed" names the owner question in [Owner questions](#owner-questions).

| # | Candidate (comparison gap) | Verdict | Where | Size | Owner yes needed? |
|---|---|---|---|---|---|
| A1 | Variant contents in `koko state` (gap 1) | ADD NOW | Issue 03 | S | no |
| A2 | Template contents in `koko templates` (gap 1) | ADD NOW | Issue 08 | S | no |
| A3 | Skill reads template and variant contents | ADD NOW | Issue 10 | S | no |
| A4 | `changed` is true for a command that writes settings | ADD NOW | spec Reply, Issue 08 | S | Q9 (engineering default: yes) |
| A5 | `koko save <name> --overwrite` (gap 10, part) | ADD NOW | Issue 08 | S | Q5, reopens spec.md:260 |
| A6 | `displays[].name` (gap 8, part) | ADD NOW | Issue 03 | S | Q7, reopens spec.md:261 |
| N1 | `koko rules`, `rule-set`, `rule-remove`, `prefer` (gaps 2, 3, part of 8) | NEW ISSUE 11 | after 10 | S-M | Q1, Q2, reopen spec.md:260 |
| N2 | `koko variant-add`, `variant-rename`, `variant-delete` (gap 4) | NEW ISSUE 12 | after 10 | M | Q3, reopens spec.md:260 |
| N3 | `koko seat`, `koko unseat` (gap 5) | NEW ISSUE 13 | after 10 | M | Q4, new scope |
| N4 | `koko focus <window-key>` (gap 6) | NEW ISSUE 14 | after 10 | S | Q6, reopens spec.md:261 |
| N5 | `koko move-workspace` (gap 7) | NEW ISSUE 15 | after 10 | S-M | Q8, spec.md:259 names it a follow-up candidate |
| D1 | Zone geometry: `zones set`, `template define` (gap 9) | DEFER | after zone-layout-editor | M-L | - |
| D2 | Accordion marks from the CLI (gap 9) | DEFER | with D1 | S-M | - |
| D3 | Template rename and delete (gap 10, rest) | DEFER | later | S | - |
| D4 | `explain --window` (gap 11) | DEFER | later | M | - |
| D5 | `apply plan.json` (gap 13) | DEFER | later | L | - |
| D6 | A variant's remembered window placements in `koko state` | DEFER | later | S | - |
| D7 | Variant commands on a hidden workspace (`--workspace`) | DEFER | later | S | - |
| D8 | Read of hotkeys, border, inset, accordion padding | DEFER | later | S | - |
| D9 | `koko place --window <key> --free` (smaller item) | DEFER | later | M | - |
| R1 | `displays[].previousWorkspace`, `buildMode` (gap 8, rest) | REJECT | - | - | - |
| R2 | `--display name:<text>` selector (gap 8) | REJECT | - | - | - |
| R3 | Bounded wait `state --since` (gap 12) | REJECT | - | - | - |
| R4 | `settings check`, `settings reload`, a CLI quit (gap 13, question 6) | REJECT | - | - | - |
| R5 | Writing hotkeys, border, inset, padding | REJECT | - | - | - |
| R6 | `koko swap` (smaller item) | REJECT | - | - | - |
| R7 | `koko new --template` (smaller item) | REJECT | - | - | - |
| R8 | `rules apply` to open windows | REJECT | - | - | - |
| R9 | A separate `template show` / `variant show` command | REJECT | - | - | - |
| R10 | Missing apps in the read model (gap 5, second half) | REJECT | - | - | - |

## Settings writes and `--if-rev`

The revision key is the read model without titles, app names and live fields (spec.md:134). Templates, app rules and preferred displays live in the Engine's `settings`, not in the read model, so a settings write never moves the revision. This applies to the planned `koko save` and to N1. The rule proposed for all of them:

- `--if-rev` is accepted and checked as on every mutation. It guards what the command resolved from a state read: that the workspace number still exists, that the display is still connected, that the zones `save` copies are the ones the agent read. It does not guard the settings themselves.
- No settings revision is added. Each settings command sets one keyed value (an app's rule, a workspace's preferred display, a template by name) and sends no list the client read earlier. Two writers on the same key are last-writer-wins, which is what the Settings window does today.
- `changed` is true when the stored value differs (A4). Without this, a successful `rule-set` would always answer `changed: false`, because spec.md:113 defines `changed` by the revision.
- Variant CRUD (N2) and seats (N3) are different: they change `WorkspaceState`. With A1 the variants and their seats are in the read model, so they move the revision and `--if-rev` guards them in full. This is the main reason A1 puts variant contents in `koko state` and not in a separate read command.

## ADD NOW

### A1. `koko state` shows every variant's zones and seated apps

**Why.** Issue 03 plans `variants: [{"active", "name", "number"}]`. Seats and zones are printed only for the active variant, through the workspace's `zones[]` ([ReadModel.swift:163-190](https://github.com/diegorv/koko.spaces/blob/cf683a61861576e7bef58d392b711f2c796a2c96/Sources/KokoCore/ReadModel/ReadModel.swift#L163-L190) reads `workspace.arrangements`, which is the active variant's, [Workspace.swift:34-37](https://github.com/diegorv/koko.spaces/blob/cf683a61861576e7bef58d392b711f2c796a2c96/Sources/KokoCore/Workspace/Workspace.swift#L34-L37)). An agent cannot tell what `koko variant 2` holds before applying it, and applying it moves windows.

**Contract.** Each entry of a workspace's `variants` gains `zones`, for the current display configuration, in layout order:

```json
"variants": [
  {"active": true, "name": "side by side", "number": 1, "zones": [
    {"accordion": null, "apps": ["com.google.Chrome"], "height": 1, "number": 1, "width": 0.5, "x": 0, "y": 0},
    {"accordion": null, "apps": [], "height": 1, "number": 2, "width": 0.5, "x": 0.5, "y": 0}]},
  {"active": false, "name": "stacked", "number": 2, "zones": [
    {"accordion": "vertical", "apps": [], "height": 1, "number": 1, "width": 1, "x": 0, "y": 0}]}
]
```

- `zones` is `[]` for a variant with no layout in the current configuration. Every key is always present, `accordion` as `null` when unmarked, as in the workspace's `zones[]`.
- A variant zone has no `id` and no `display`: zone ids are not selectors (spec.md:98), and an inactive variant is shown nowhere. `number` is the selector N3 uses.
- The workspace's own `zones[]` stays as it is (every schema 5 key stays). For the active variant the two lists describe the same zones.
- Both sources print it: variants are saved in `state.json`.
- It enters the revision key. Seats change only in the arrangement in use ([WorkspaceState+Seats.swift:2-13](https://github.com/diegorv/koko.spaces/blob/cf683a61861576e7bef58d392b711f2c796a2c96/Sources/KokoCore/Workspace/WorkspaceState+Seats.swift#L2-L13)), which the key already covers through `zones[].apps`, so this adds no new revision movement today.

**Reuses.** `Variant.arrangements[currentConfiguration]` and the mapping the read model already does for zones. No Event, no Engine change. The shape matches what `variantDefinitions` writes to `settings.json` ([WorkspaceState+VariantDefinitions.swift:10-24](https://github.com/diegorv/koko.spaces/blob/cf683a61861576e7bef58d392b711f2c796a2c96/Sources/KokoCore/Workspace/WorkspaceState+VariantDefinitions.swift#L10-L24)), but it is read from the state, so unnumbered workspaces are covered too.

**Size, seam.** S. `ReadModelTests`, exact JSON.

**Reopens.** Nothing. It is not the excluded `affected` diff (spec.md:261).

**Edits.**
- spec.md:148: the `variants` bullet becomes `[{"active", "name", "number", "zones"}]`, with one sentence on `zones` (current configuration, `number`, fractions, `accordion`, `apps`).
- spec.md:43 (the `ReadModel` row): "each workspace's `variants`" gains "with their zones and seated apps".
- Issue 03, What to build, the `variants` bullet: add the `zones` key and the sentence above. Change "It lets an agent plan `koko variant`" to say the agent can see each variant's zones and seats before applying it.
- Issue 03, Notes, the revision-key bullet: `variants[].zones` enters the key.
- Issue 03, Test first: `"show all, left-alone windows and the variants are in the model and in the revision key"` gains the zones in its exact JSON. Add `ReadModelTests."each variant lists its zones and seated apps for the current display configuration, and none for a variant with no layout there"` (two variants with different layouts, a seat only in the inactive one, a third with no layout).
- Issue 03, the two existing exact-JSON tests named under "Changes to existing tests": their `variants` gain `zones`.
- Issue 03, the `docs/spec/koko-state.md` checkbox: document `variants[].zones`.

### A2. `koko templates` prints each template's zones

**Why.** Issue 08 plans a JSON array of names. An agent then picks a template by name alone and cannot tell Thirds from "My wide layout". Changing the output from strings to objects after Issue 08 ships would break the contract (spec.md:53), so the shape should be set before it is built.

**Contract.** `koko templates` (a read; no `--json`; exit 69 when koko is not running; needs neither trust nor launch, as planned) prints, pretty-printed with sorted keys:

```json
[
  {"builtIn": true, "name": "Halves", "zones": [
    {"accordion": null, "height": 1, "number": 1, "width": 0.5, "x": 0, "y": 0},
    {"accordion": null, "height": 1, "number": 2, "width": 0.5, "x": 0.5, "y": 0}]},
  {"builtIn": false, "name": "Reading", "zones": [...]}
]
```

- Order as planned: `BuiltInTemplates.all`, then the owner's in saved order.
- `zones` uses the same keys as A1 without `apps` (a template is zones only, GLOSSARY "Template"). `accordion` comes from the template's marks ([Template.swift:4-8](https://github.com/diegorv/koko.spaces/blob/cf683a61861576e7bef58d392b711f2c796a2c96/Sources/KokoCore/Zones/Template.swift#L4-L8), [TemplateAccordion.swift](https://github.com/diegorv/koko.spaces/blob/cf683a61861576e7bef58d392b711f2c796a2c96/Sources/KokoCore/Zones/TemplateAccordion.swift)).
- The `choices` of `no_such_template` stay names.
- An agent can compare a workspace's `zones[]` with a template's to see which template a workspace uses, as the build panel does.

**Reuses.** `BuiltInTemplates.all + settings.templates`, already handed to the resolver. No Event.

**Size, seam.** S. `CommandReplyTests` (wire), `KokoCommandTests` (output).

**Reopens.** Nothing.

**Edits.**
- spec.md:154: "prints a JSON array of template names" becomes "prints a JSON array of templates, each `{"builtIn", "name", "zones"}`".
- Issue 08, the `koko templates` paragraph of What to build: the same change.
- Issue 08, Notes, "The wire": the `templates` success shape carries an array of objects, not strings. Define one small `Codable` value in KokoCore for it.
- Issue 08, Test first: `CommandReplyTests."a templates reply encodes as one sorted line"` and `KokoCommandTests."templates prints the names as a JSON array"` take the object shape; rename the second to `"templates prints each template with its zones"`. Add a case with a user template that carries an accordion mark.
- Issue 08, the `docs/spec/cli.md` checkbox: document the shape.

### A3. The skill reads template and variant contents

**Edits to Issue 10.** In the loop, step 3 ("Plan with stable selectors") gains: choose a template by its zones in `koko templates`, and a variant by its `zones` and `apps` in `koko state`, not by name alone. No other change. Each new Issue (11-15) adds its own lines to the skill, so Issue 10 stays as planned otherwise.

### A4. `changed` is true for a command that writes settings

**Why.** Issue 08 says `koko save` replies `changed: false`, because nothing in the state changes. An agent reads `changed: false` as "nothing happened" (spec.md:113, "a no-op"). N1 adds three more settings commands with the same problem.

**Contract.** spec.md:113 becomes: "`changed` is true when the revision moved, or when the command wrote settings (`save`, and the rule commands if they are added); with `--dry-run`, when it would." `revision` in the reply is unchanged after a settings-only command.

**Reuses.** Issue 02's `EngineReply` is not changed. The command payload (`CommandResolution`) gains one flag, `wroteSettings`, and the command layer ORs it into the reply's `changed`.

**Size, seam.** S. `EngineRequestTests."koko save adds the display's zones as a user template and writes the settings"` expects `changed: true`, and a dry run `changed: true` with nothing written.

**Reopens.** No owner decision, but it changes a sentence of a ready Issue, so it is listed as Q9. If the answer is no, `save` and the N1 commands answer `changed: false` on success and the skill must say so.

**Edits.** spec.md:113 as above. Issue 08: "so the reply is `changed: false`" becomes "`changed: true` when the template was saved"; the test above.

### A5. `koko save <name> --overwrite` (NEEDS OWNER YES, Q5)

**Why.** `save` refuses a taken name. An agent that adjusts a layout it saved earlier must invent a new name each time, and templates pile up with no delete (D3). The panel already has Overwrite ([UserSettings+Templates.swift:47-56](https://github.com/diegorv/koko.spaces/blob/cf683a61861576e7bef58d392b711f2c796a2c96/Sources/KokoCore/Settings/UserSettings+Templates.swift#L47-L56)).

**Contract.** `koko save <name> [--overwrite] [--display <display>] [--json] [--dry-run] [--if-rev <revision>]`.
- Without `--overwrite`: as planned.
- With `--overwrite` and a user template of that name (ignoring case): its zones and marks are replaced, its name and place kept. `changed: true` (A4).
- With `--overwrite` and no template of that name: saved as new.
- With `--overwrite` and a built-in name: `refused`, "a built-in template cannot be overwritten" (exit 4).
- Focus: none. No window moves.

**Reuses.** `UserSettings.overwriteTemplate`, then `writeSettings([.templates])`, as `Engine.overwriteTemplate` does without its build-mode guard ([Engine+Templates.swift:62-70](https://github.com/diegorv/koko.spaces/blob/cf683a61861576e7bef58d392b711f2c796a2c96/Sources/KokoPlatform/Engine/Engine+Templates.swift#L62-L70)).

**Size, seam.** S. `EngineRequestTests`, `CommandParserTests`.

**Reopens.** spec.md:260 ("overwriting ... templates").

**Edits if yes.** spec.md:70 gains `[--overwrite]`; spec.md:260 drops "overwriting" from the template clause; Issue 08's `save` paragraph, parser test and one Engine test gain the flag.

### A6. `displays[].name` (NEEDS OWNER YES, Q7)

**Why.** The owner says "the Dell" or "the MacBook", and the agent has only `<uuid>#<index>`, `isMain` and frames to guess from.

**Contract.** Each entry of `displays` gains `name`: the name macOS gives the display, or `null`. From the file it is always `null`. It is a live field and is not in the revision key. No selector is added (R2): the agent maps the name to the key itself.

**Reuses.** `LiveDisplayProvider.names()` ([LiveDisplayProvider.swift:26-32](https://github.com/diegorv/koko.spaces/blob/cf683a61861576e7bef58d392b711f2c796a2c96/Sources/KokoPlatform/Displays/LiveDisplayProvider.swift#L26-L32)), which the Settings window already uses ([SettingsWindowView.swift:36](https://github.com/diegorv/koko.spaces/blob/cf683a61861576e7bef58d392b711f2c796a2c96/Sources/KokoSpaces/SettingsWindowView.swift#L36)). The core `Display` has no name ([Display.swift](https://github.com/diegorv/koko.spaces/blob/cf683a61861576e7bef58d392b711f2c796a2c96/Sources/KokoCore/Displays/Display.swift)) and should not gain one: the names reach the read model through `ReadModelLiveInputs` (a `[String: String]` by display key), and the Engine gets them from an injected closure, as it gets `appName`.

**Size, seam.** S. `ReadModelTests` (live and file), `EngineRequestTests` with a fake names closure.

**Reopens.** spec.md:261 ("display names in the read model").

**Edits if yes.** spec.md:144-150 gains `displays[].name` among the live fields; spec.md:261 drops the item; Issue 03 gains the key, the live input and the two test expectations. If the yes comes after Issue 03 is built, it moves into Issue 11.

## NEW ISSUES

Each new Issue uses Issue 04's contract (parser, `CommandResolver`, `perform`, reply, exit codes, `--json`, `--dry-run`, `--if-rev`), adds its commands to `docs/spec/cli.md` and to `skills/koko/SKILL.md`, and adds one line to the Release gate. None adds an error code or an exit class: the table at spec.md:122-130 covers them.

Verb style: flat, hyphenated verbs, as `show-all`. `koko variant add` is not used because `koko variant <name|n>` already takes a name, and a variant named "add" would be ambiguous.

### N1. Issue 11: koko rules, rule-set, rule-remove and prefer (NEEDS OWNER YES, Q1 and Q2)

**Why.** "Put Slack on workspace 3 automatically" is the most common customization an agent is asked for, and today it means asking the owner to open the Settings window. The agent also cannot see the rules that explain why a window opened where it did.

**Contract.**

```
koko rules
koko rule-set <bundle-id> <workspace>
koko rule-remove <bundle-id>
koko prefer <workspace> <display>
koko prefer <workspace> --clear
```

`koko rules` is a read (no `--json`, a usage error; exit 69 when koko is not running; needs neither trust nor launch). It prints the Engine's live settings, not the file:

```json
{
  "appRules": [{"app": "com.tinyspeck.slackmacgap", "workspace": 3}],
  "preferredDisplays": [{"display": "37D8832A-2D66-02CA-B9F7-8F30A301B230#0", "workspace": 4}]
}
```

`appRules` is in rule order; `preferredDisplays` is sorted by workspace number, `display` a display key, listed whether or not it is connected.

The mutations take `--json`, `--dry-run` and `--if-rev`:

- `<bundle-id>` is taken as typed. Blank, or with whitespace, is a usage error (exit 2).
- `<workspace>` is the workspace selector (spec.md:81-85). It must resolve to a numbered workspace, because a rule and a preferred display are kept by number ([AppRule.swift:4-14](https://github.com/diegorv/koko.spaces/blob/cf683a61861576e7bef58d392b711f2c796a2c96/Sources/KokoCore/Settings/AppRule.swift#L4-L14), ADR-0011). Unknown: `no_such_workspace` with choices. Unnumbered: `refused`, "workspace <name> has no number".
- `<display>` is the display selector (spec.md:87-94), resolved to a key when the request runs, and that key is stored. Not connected: `no_such_display`.
- `rule-set` adds the rule last, or changes the app's rule in place. The same value again is `ok: true, changed: false`.
- `rule-remove` for an app with no rule is `ok: true, changed: false`.
- `prefer --clear` removes the preference; `prefer` with neither a display nor `--clear`, or with both, is a usage error.
- Reply: `changed` per A4; `display` and `workspace` are null; `revision` does not move.
- Focus: none. No window moves: a rule "never moves a window koko already tracks" (GLOSSARY "App rule"). To move open windows the agent uses `send --window`.
- Trust and ready are checked as for every mutation.

**Reuses and what is new.** The mutation is `Engine.setAppRule` and `Engine.setPreferredDisplay` ([Engine+Settings.swift:53-78](https://github.com/diegorv/koko.spaces/blob/cf683a61861576e7bef58d392b711f2c796a2c96/Sources/KokoPlatform/Engine/Engine+Settings.swift#L53-L78)). They cannot be called as they are, for three reasons the comparison did not note: they return nothing and silently ignore a bad value, they have no dry run, and they hand the rules to the core with `send(.appRulesChanged)`, which enqueues the event behind the request. The Issue therefore:
- validates in the resolver, so the setters' silent guards are never reached;
- follows the path Issue 08's `save` ships for a settings write inside a request (skipped on a dry run);
- returns `[.appRulesChanged(rules:preferredDisplays:)]` as the request's events, so the core has the new rules before the reply and a dry run handles the event on its copy. No new core Event.
The Settings window keeps calling the existing setters.

**Size, seam.** S-M. `CommandResolverTests` (selectors, refusals), `CommandParserTests`, `EngineRequestTests` (a rule is written once to `FakeSettings`, the core's `appRules` holds it when the reply returns, a dry run writes nothing), `KokoCommandTests` (`rules` output).

**Reopens.** spec.md:260, "Settings from the CLI: ... app rules, preferred displays". Q1 covers the read alone, Q2 the writes. With Q1 yes and Q2 no, the Issue is `koko rules` only (S).

**Blocked by.** 08 (the settings write path of `save`), 10 (the skill file).

**Edits if yes.** spec.md:55-75 gains the five lines; spec.md:260 drops "app rules, preferred displays" (hotkeys, border and inset stay out); spec.md:113 as A4; the skill gains: read `koko rules` before writing one, a rule affects only new windows, find a closed app's bundle id with `osascript -e 'id of app "Name"'`.

### N2. Issue 12: koko variant-add, variant-rename and variant-delete (NEEDS OWNER YES, Q3)

**Why.** `koko variant` applies only variants a person built in the panel. An agent asked for "a second arrangement of this workspace with the browser full width" has no way to create it.

**Contract.**

```
koko variant-add <name> [--display <display>]
koko variant-rename <name|n> <new-name> [--display <display>]
koko variant-delete <name|n> --yes [--display <display>]
```

All take `--json`, `--dry-run` and `--if-rev`. They act on the workspace the display shows, as `koko variant` does.

- Resolver steps 1, 2 and 4 of Issue 08 (display selector; no busy check; a display that shows no workspace is `refused`).
- `variant-add`: a copy of the active variant, with its placements and seats in every display configuration, added last, which becomes the active one. No window moves. A blank name is a usage error. A name another variant has, ignoring case: `refused`, "variant <name> exists". A tenth variant: `refused`, "a workspace has at most 9 variants".
- `variant-rename`: the variant selector of Issue 08 (digits are a 1-based number, anything else a name); unknown is `no_such_variant` with the same choices. The new name follows the same rules; a variant may keep its own name in another case.
- `variant-delete`: without `--yes` a usage error unless `--dry-run`, as `delete`. The last variant: `refused`, "a workspace keeps one variant". Deleting the active variant activates the first one and re-arranges the windows; then `messages` holds "Zone ids changed; read koko state again.". During show all, deleting the active variant is `refused`, "show all is on", as `koko variant` is.
- Reply: `display` is the display used; `changed` from the revision (variant names and, with A1, their zones are in the key).
- Focus: none.

**Reuses and what is new.** The rule bodies of `addVariant`, `renameVariant` and `deleteVariant` ([WorkspaceState+Variants.swift:137-190](https://github.com/diegorv/koko.spaces/blob/cf683a61861576e7bef58d392b711f2c796a2c96/Sources/KokoCore/Workspace/WorkspaceState+Variants.swift#L137-L190)) and `Workspace.refusal(forVariantName:renaming:)`. All three are guarded by `workspaceOnBuildDisplay` (`:191-196`), so three unguarded twins are added, as Issue 08 does for `applyTemplate` and `applyVariant`: each body is extracted, and the existing event becomes the build-display guard followed by the body. `settings.variants` follows through `writeVariantsIfChanged` in `Engine.process` ([Engine.swift:283](https://github.com/diegorv/koko.spaces/blob/cf683a61861576e7bef58d392b711f2c796a2c96/Sources/KokoPlatform/Engine/Engine.swift#L283)), with nothing added. Each twin gets a `RandomEvents` branch.

**Size, seam.** M. `VariantTests` ("in build mode on that display the twin gives the same state and effects as the panel's event", and each rule outside build mode), `CommandResolverTests`, `CommandParserTests`, one `EngineRequestTests` case showing the variants copy is written.

**Reopens.** spec.md:260 ("adding, renaming or deleting variants"). `--yes` on `variant-delete` also touches roadmap decision 11 as spec.md:78 states it ("No other command asks for confirmation"); the panel asks before deleting a variant, and the delete cannot be undone.

**Blocked by.** 08 (the variant selector and the twin pattern), 10.

**Edits if yes.** spec.md:55-75 gains the three lines; spec.md:78 names `variant-delete` next to `delete`; spec.md:126 (exit 2) gains "`variant-delete` without `--yes`"; spec.md:232 lists the three events; spec.md:260 drops the variant clause; spec.md:322 names Issue 12 among those that edit `Event` and `RandomEvents`.

### N3. Issue 13: koko seat and koko unseat (NEEDS OWNER YES, Q4)

**Why.** A seat is how a variant says "Slack goes in zone 2". Today a seat is recorded only by snapping a live window (docs/spec/build-mode-and-templates.md, "Seats", Recording), so an agent can seat only an app that has a window on a shown workspace. A seat for an app whose window sits in a hidden workspace is useful at once: a variant change gathers that window into the zone (`gatherSeatedApps`, [WorkspaceState+Seats.swift:101-139](https://github.com/diegorv/koko.spaces/blob/cf683a61861576e7bef58d392b711f2c796a2c96/Sources/KokoCore/Workspace/WorkspaceState+Seats.swift#L101-L139)). A seat for a closed app takes effect when the owner opens it. D2 holds: nothing is launched.

**Contract.**

```
koko seat <bundle-id> <zone> [--variant <name|n>] [--display <display>]
koko unseat <bundle-id> [--variant <name|n>] [--display <display>]
```

Both take `--json`, `--dry-run` and `--if-rev`.

- The workspace is the one the display shows. `--variant` defaults to the active variant and takes Issue 08's selector (`no_such_variant`).
- `<zone>` is the zone's `number` in that variant's layout for the current display configuration (`variants[].zones[].number`, A1). Past the layout: `no_such_zone` with choices `"1"`...`"k"`, empty with no layout.
- `seat`: the app leaves every other zone of that arrangement and goes last in the zone's list, as a snap does (`seatApp`, `:2-13`). Already last in that zone: `changed: false`.
- `unseat`: removes the app's seat there; no seat is `changed: false`.
- Only the current display configuration changes, as for a recorded seat.
- No window moves and nothing is focused, in any variant (UX-16). When the workspace has an open window of the app, `messages` holds "A window of <app> is open and stays where it is; use koko zone --window to move it." For an open window on a shown workspace, `zone --window` is the right command and records the seat itself (Issue 09).
- Not refused during show all: nothing moves.
- Reply: `display` is the display used; `changed` from the revision (seats are in the key through A1).

**Reuses and what is new.** `Arrangement.unseat` and the append of `seatApp`. `seatApp` writes only the arrangement in use, so two new core events are needed, `seatApp(BundleID, zone: Int, variant: Int, on: DisplayID)` and `unseatApp(BundleID, variant: Int, on: DisplayID)`, whose bodies address a variant's arrangement by index. Invariant 12 (an app sits in at most one zone of an arrangement) holds because the body unseats first. `settings.variants` follows through `writeVariantsIfChanged`.

**Size, seam.** M. `SeatsTests` (state in, state out, invariants), `CommandResolverTests`, `RandomEvents` branches.

**Reopens.** No Out of Scope line names seats. It is new scope, and build-mode-and-templates.md lists "Listing or editing seats in the panel or the overlay" as not covered by a default the owner took, so it is asked (Q4).

**Blocked by.** 03 (A1 gives the zone numbers of an inactive variant), 08, 10.

**Edits if yes.** spec.md:55-75 gains the two lines; spec.md:232 lists the two events; spec.md:322 names Issue 13; the skill gains the seat-versus-rule sentence: a rule picks the workspace, a seat picks the zone, and a rule wins.

### N4. Issue 14: koko focus brings a window forward by its key (NEEDS OWNER YES, Q6)

**Why.** `send --window` and `zone --window` move no focus, by the owner's answer, so a window an agent places can stay behind another. After arranging, the agent has no way to bring forward the one window the owner should see.

**Contract.** `koko focus <window-key> [--json] [--dry-run] [--if-rev <revision>]`.

- Unknown key: `no_such_window`, with the choices Issue 09 gives.
- A left-alone window: `refused`, "window <key> is left alone".
- A window whose workspace no display shows (and show all is off): `refused`, "window <key> is not shown; switch to its workspace first", as `zone --window`.
- Otherwise the window is raised and its app activated. The keyboard moves to it, away from the agent's terminal. That is the purpose of the command, and the skill says to use it last.
- Reply: `focusOnly: true`, `display` the window's display, `changed: false` (focus is not in the revision key).

**Reuses and what is new.** `Effect.focus(window:binding:)` ([Effect.swift:15](https://github.com/diegorv/koko.spaces/blob/cf683a61861576e7bef58d392b711f2c796a2c96/Sources/KokoCore/Events/Effect.swift#L15)). One new core event, `focusWindow(WindowKey)`, which returns that effect and changes no state: the `activated` event that follows does the focus bookkeeping, as after a click.

**Size, seam.** S. A `(state, event) -> effects` test, `CommandResolverTests`, one `EngineRequestTests` case asserting the focus call in `FakeWindowSystem.calls`.

**Reopens.** spec.md:261 ("focusing a window by key").

**Blocked by.** 09 (the window-key resolver), 10.

**Edits if yes.** spec.md:55-75 gains the line; spec.md:239 (Focus) gains "`focus` moves the keyboard"; spec.md:261 drops the item; spec.md:232 and :322 name the event and the Issue.

### N5. Issue 15: koko move-workspace puts a workspace on a display (NEEDS OWNER YES, Q8)

**Why.** With display A showing X and display B showing Y, `koko switch X --display B` only moves focus (`focusOnly`). Putting X on B takes two switches and a third workspace to leave on A, and it is not a swap. ADR-0010 records that "a 'move this workspace to the other monitor' command is needed" (line 53).

**Contract.** `koko move-workspace <workspace> --display <display> [--json] [--dry-run] [--if-rev <revision>]`. `--display` is required; without it, a usage error.

- The workspace is hidden: the display switches to it, exactly as `koko switch <workspace> --display <display>`.
- The display already shows it: `ok: true, changed: false`.
- Another display shows it: the two displays swap their shown workspaces, as ⌃⌥⌘→/← do. Like the hotkey, it ends show all, build mode and the name prompt, the destination becomes the focused display, and the moved workspace's front member is focused.
- Reply: `display` is the destination; `focusOnly: false`.

**Reuses and what is new.** The swap body of `moveShownWorkspace` ([WorkspaceState+MoveWorkspace.swift:21-36](https://github.com/diegorv/koko.spaces/blob/cf683a61861576e7bef58d392b711f2c796a2c96/Sources/KokoCore/Workspace/WorkspaceState+MoveWorkspace.swift#L21-L36)), extracted to take the two displays; the hotkey's rule becomes "pick the neighbour, then swap". One new core event, `swapShownWorkspaces(DisplayID, DisplayID)`. The hidden case resolves to `switchTo(id, display:)` from Issue 04, with no new event.

**Size, seam.** S-M. `MoveWorkspaceTests` (the swap event equals the hotkey's result for the neighbouring display), `CommandResolverTests` on fixture A.

**Reopens.** No decision: spec.md:259 calls it "a candidate for a follow-up". Adding it to this feature is a scope call. `--display focused` is an explicit summon, which spec.md:259 lists as out; the default proposed is to accept it because the caller typed it.

**Blocked by.** 04, 10.

**Edits if yes.** spec.md:55-75 gains the line; spec.md:259's last sentence becomes "`move-workspace` is Issue 15"; spec.md:232 and :322.

## DEFER

- **D1. Zone geometry (`zones set --file`, `template define --file`).** The zone-layout-editor feature is `needs-triage` and ADR-0012 changes what a layout may be (holes, one apply event). A CLI path should reuse that apply event and its validation, not precede it. Until then an agent picks among built-in and saved templates, which A2 makes readable. Reopens spec.md:262.
- **D2. Accordion marks (`koko accordion <zone> horizontal|vertical|off`).** `setAccordion` is guarded by build mode ([WorkspaceState+Accordion.swift:122-130](https://github.com/diegorv/koko.spaces/blob/cf683a61861576e7bef58d392b711f2c796a2c96/Sources/KokoCore/Workspace/WorkspaceState+Accordion.swift#L122-L130)) and would need a twin. A template keeps its marks, so an agent can already apply a marked layout the owner saved. It belongs with D1 as "zone authoring". Reopens spec.md:261.
- **D3. Template rename and delete.** Rename has little agent value. Delete has no code anywhere (build-mode-and-templates.md, Not covered). A5 removes the main reason to delete. Reopens spec.md:260.
- **D4. `explain --window`.** `leftAlone` is already in the read model (Issue 03), and `koko rules` plus A1 answer "why did this window go there". Add it when a real agent session shows what is still unclear.
- **D5. `apply plan.json`.** L, and `--if-rev` chained from each reply already stops a plan when the desk changes. Reopens spec.md:261.
- **D6. A variant's remembered placements.** `activateVariant` puts a window first where the variant remembers it, then at its seat ([WorkspaceState+Variants.swift:4-31](https://github.com/diegorv/koko.spaces/blob/cf683a61861576e7bef58d392b711f2c796a2c96/Sources/KokoCore/Workspace/WorkspaceState+Variants.swift#L4-L31)). A1 shows seats, not that memory, so a prediction can be wrong for a window the variant has placed before. `--dry-run` and a re-read cover it for now.
- **D7. `--workspace` on the variant and seat commands.** The rule bodies take a workspace index and `activateVariant` handles a hidden workspace (step 4 of its doc comment), so twins keyed by workspace would work. The planned `koko variant` uses `--display`; keeping one addressing rule is worth more than the extra reach now.
- **D8. Reading hotkeys, border, inset and padding.** No customization of workspaces or arrangements depends on them.
- **D9. `koko place --window <key> --free <x,y,w,h>`.** A free placement by frame needs its own event and frame rules. Reopens spec.md:261.

## REJECT

- **R1. `displays[].previousWorkspace` and `buildMode`.** The agent has the workspace a display showed from its own read before the switch. No planned command behaves differently in build mode (Issue 08, resolver step 2), and putting build mode in the read model would make ending it move the revision, against spec.md:134.
- **R2. `--display name:<text>`.** With A6 the agent maps a name to a key itself. A name selector adds an `ambiguous` case for two displays of one model, for no gain.
- **R3. Bounded wait.** The owner answered on 2026-11-23: the verify gap stays a stated limit, with no `--wait`. `koko ping` returns the revision, so polling is one cheap call.
- **R4. `settings check`, `settings reload`, and a CLI quit.** N1 removes the need to edit `settings.json` by hand. Reload reverses a documented rule (persistence-and-recovery.md, "Reading a hand edit ... while koko runs"), and spec.md:227 says the server never sends `.quit`.
- **R5. Writing hotkeys, border, inset, padding.** They change how the owner's hands work, not what an agent arranges, and the bar top inset is not live ([Engine+Settings.swift:19-26](https://github.com/diegorv/koko.spaces/blob/cf683a61861576e7bef58d392b711f2c796a2c96/Sources/KokoPlatform/Engine/Engine+Settings.swift#L19-L26)).
- **R6. `koko swap`.** Two `zone --window` calls with a chained `--if-rev` do it.
- **R7. `koko new --template`.** `new` then `template` is two guarded commands, and the option would add a parameter to Issue 07's event.
- **R8. `rules apply`.** A rule never moves a tracked window (GLOSSARY "App rule"), and UX-16 says koko never re-arranges what the user arranged. The agent reads the rules and sends the windows it means with `send --window`.
- **R9. `template show` and `variant show`.** A1 and A2 put the contents in the two reads the agent already makes. Separate commands would also keep variant contents out of the revision key.
- **R10. Missing apps in the read model.** The comparison says an agent cannot see a missing app. No code in `Sources/` creates one: no member's `window` is ever set to nil, and `closedAppPolicy` is stored but never read (spec.md:178). There is nothing to print.

## Owner questions

Each is a yes or no. A no leaves Issues 01-10 and the ADD NOW items A1-A3 unaffected.

1. **Reading app rules and preferred displays.** May `koko rules` print the app rules and preferred displays? This reopens spec.md:260 for reads only.
2. **Writing app rules and preferred displays.** May `koko rule-set`, `koko rule-remove` and `koko prefer` change them, through the same code the Settings window uses? This reopens spec.md:260 for these two settings only; hotkeys, border and inset stay out.
3. **Variant add, rename and delete.** May an agent add, rename and delete variants (Issue 12), with `--yes` required on `variant-delete`? This reopens spec.md:260, and `--yes` adds a second confirmation to roadmap decision 11.
4. **Seats without a window.** May an agent seat an app in a zone of a variant, and unseat it, with no window of the app involved (Issue 13)? No window moves and no app is launched.
5. **Overwriting a template.** May `koko save <name> --overwrite` replace one of your templates? This reopens spec.md:260 for overwrite only; built-ins are never overwritten.
6. **Focus by key.** May `koko focus <window-key>` raise a window and give it the keyboard (Issue 14)? This reopens spec.md:261.
7. **Display names.** May `koko state` print each display's macOS name? This reopens spec.md:261.
8. **Move a workspace to a display.** Should `koko move-workspace <workspace> --display <display>` be part of this feature (Issue 15), with `--display` required and `--display focused` accepted?
9. **`changed` for settings writes.** May `koko save` answer `changed: true` when it saved a template, changing one sentence and one test of Issue 08? The alternative is `changed: false` for every settings command.
10. **Order.** Should Issues 11-15 run after Issue 10, each updating the skill, so that Issues 01-10 ship as planned? The alternative is to run them before 10 and write the skill once, which delays the skill and the Release gate.

## Proposed Tickets table

Issues 01-10 are unchanged in number, order and blockers. A1, A2 and A3 change the text of 03, 08 and 10 only. Rows 11-15 exist only with the owner's yes to the question named.

| # | Issue | Blocked by | Status |
|---|---|---|---|
| 01 | koko ping answers over a per-user socket | none | ready-for-agent |
| 02 | The Engine answers a request after the state is written, with a revision | none | ready-for-agent |
| 03 | koko state reads the live desk with a revision (+ A1; + A6 with Q7) | 01, 02 | ready-for-agent |
| 04 | koko switch switches a display, with --dry-run and --if-rev | 03 | ready-for-agent |
| 05 | koko send and koko zone move the front window | 04 | ready-for-agent |
| 06 | koko rename, koko delete and koko show-all | 04 | ready-for-agent |
| 07 | koko new creates a named workspace without the prompt | 04 | ready-for-agent |
| 08 | koko template, koko variant and koko save work without build mode (+ A2; + A4 with Q9; + A5 with Q5) | 04 | ready-for-agent |
| 09 | koko send and koko zone move a window by its key | 05 | ready-for-agent |
| 10 | A Claude Code skill teaches agents the koko loop (+ A3) | 05, 06, 07, 08, 09 | ready-for-agent |
| 11 | koko rules, rule-set, rule-remove and prefer read and write app rules and preferred displays | 08, 10 | needs Q1, Q2 |
| 12 | koko variant-add, variant-rename and variant-delete work without build mode | 08, 10 | needs Q3 |
| 13 | koko seat and koko unseat seat an app in a zone without a window | 03, 08, 10 | needs Q4 |
| 14 | koko focus brings a window forward by its key | 09, 10 | needs Q6 |
| 15 | koko move-workspace puts a workspace on a display | 04, 10 | needs Q8 |

- 11-15 are independent of each other. 12, 13, 14 and 15 change `Event` and edit `RandomEvents.swift` and `RandomSequenceTests.swift`, so the relay runs them one at a time, as it does 04, 07, 08 and 09 (spec.md:322). 11 adds no Event.
- Suggested order by value for customization: 11, 12, 13, then 14 and 15.
- The Release gate runs after Issue 10 as planned. Each of 11-15 adds one line to item 8 ("Commands"), checked by the owner on the commit that includes it.

## What was not checked

- Issues 01, 05, 06 and 07 were read only where they bear on these verdicts; no claim here rests on their details.
- Whether `Effect.focus` raises a window reliably on another display from a CLI request (N4) is untested: the hotkeys use it, but no hand check with the keyboard in a terminal exists.
- `rule-set` returning `appRulesChanged` as the request's events (N1) depends on how Issue 08 ships the settings write for `save`; that code does not exist yet.
- Nothing in `tmp/AeroSpace` was used beyond what the comparison already cites.
