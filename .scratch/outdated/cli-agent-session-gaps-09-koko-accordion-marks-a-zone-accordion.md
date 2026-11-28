# 09: `koko accordion` marks a zone accordion

**What to build:** The owner asked the agent twice for accordion zones ("Chrome in accordion", "GitHub Desktop and VS Code in accordion on the right"), and the CLI could not do it. Only the build-mode panel marks a zone (`BuildModePanelView.swift:97` sends `.setAccordion(dir, zone:, on:)`; the rule at `WorkspaceState+Accordion.swift:122-130` acts only in build mode, on the build display). The e2e suite works around it by seeding accordion templates in `settings.json` (`e2e/scenarios/fixtures.ts:44-69`).

With this Issue, `koko accordion` marks or clears a zone of a workspace's variant, shown or hidden, the way `koko seat` edits a variant.

**Files:** Sources/KokoCore/Events/Event.swift, Sources/KokoCore/Workspace/WorkspaceState+Accordion.swift, Sources/KokoCore/Workspace/WorkspaceState+Handle.swift, Sources/KokoPlatform/Engine/EventLogLine.swift, Sources/KokoCore/Command/CommandParser.swift, Sources/KokoCore/Command/CommandRequest.swift, Sources/KokoCore/Command/CommandResolver.swift, Sources/KokoPlatform/Engine/Engine+ReadModel.swift, Sources/KokoCore/ReadModel/KokoCommandHelp.swift, Tests/KokoCoreTests/AccordionZoneTests.swift, Tests/KokoCoreTests/CommandParserTests.swift, Tests/KokoCoreTests/CommandRequestTests.swift, Tests/KokoCoreTests/CommandResolverTests.swift, Tests/KokoPlatformTests/EngineRequestTests.swift, docs/spec/cli.md, docs/spec/build-mode-and-templates.md, skills/koko/SKILL.md, e2e/scenarios/fixtures.ts

**Blocked by:** none

**Status:** wontfix

**Notes:**

- Proposed surface:
  ```
  koko accordion <n> <horizontal|vertical> [--variant <name|n>] --workspace <ws> [--dry-run] [--if-rev R] [--json]
  koko accordion <n> --off [--variant <name|n>] --workspace <ws> …
  ```
  - `<n>` is the zone number in `variants[].zones[].number`.
  - Like `seat`, `--workspace` is required and `--display` is a usage error. It acts on the current display configuration's layout.
- Proposed core event: `markAccordion(AccordionDirection?, zone: Int, variant: Int, in: WorkspaceID)`, modelled on `seatApp`. The panel keeps `setAccordion`. Zone ids do not change, so the reply has no "read koko state again" message.
- Relayout already follows every event (`Handle.swift:32-37`). A shown workspace re-lays out at once. A hidden one gets its accordion frames when shown.
- Refusals and errors:
  - The checks run in order: workspace (`no_such_workspace`, `ambiguous`), then variant (`no_such_variant`), then zone (`no_such_zone`, with the choices).
  - Show all refuses it only when it would move windows (shown workspace, active variant), like `template` and `variant`.
  - Build mode does not refuse it.
  - The same value again gives `changed: false`.
- The settings variants mirror follows marks on numbered workspaces (`Engine.swift:444`), so the mark persists.
- `RandomEngineRun` sends the new event.
- `koko accordion-padding <points>` (a settings-only command) is optional: see question 3.
- Skill: add the command to the list, to the workspace-scoped list (`:61`) and to the show-all list (`:23`). Add "verify with `zones[].accordion`", and drop Issue 01's "no command marks an accordion".

**Owner decisions, 2026-11-27:**

- The CLI marks accordion outside build mode, on a shown or hidden workspace: `koko accordion <n> <horizontal|vertical> --workspace <ws> [--variant <name|n>]` and `--off`.
- No `koko accordion-padding` command now. Assumed, not asked: no `h`/`v` aliases, and show all refuses only a shown workspace's active variant (build mode never refuses).
- `docs/spec/build-mode-and-templates.md` is amended: "only in build mode" no longer holds.

**Questions that were asked:**

1. Build mode only was a deliberate spec rule. May the CLI mark accordion outside build mode, on a shown or hidden workspace?
2. `--off`, or a positional `off`? Should `h` and `v` aliases be accepted?
3. Should `koko accordion-padding` ship now?
4. Should show all also refuse a hidden or inactive target? Proposed: no.

- [ ] Test first, in `AccordionZoneTests`:
  - marking a shown active variant outside build mode lays the stack out at once
  - on a hidden workspace no window moves, and a switch lays it out
  - an inactive variant changes only itself, and ⌃⌥⌘L into it lays it out
  - `off` restores full-zone frames
  - an unknown workspace, variant or zone, or the same value again, changes nothing
  - in fixture A, the other display is left alone
- [ ] Test first: `CommandParserTests` (operands, `--off`, `--variant`, `--workspace`, mutation flags, each usage error), `CommandRequestTests` (one sorted line, round trip) and `CommandResolverTests` (resolves to `markAccordion`, checks the zone against the named variant, show all refusal only for a shown active variant).
- [ ] Test first, in `EngineRequestTests`: `koko accordion` marks, lays out, moves the revision and updates the `settings.json` variants; a dry run moves nothing; a hidden workspace replies `display: null`.
- [ ] `KokoCommandHelpTests`, the specs and the skill updated.
- [ ] The typecheck check and the full suite pass.

E2E: quick, day-01

## Comments

- 2026-11-27: opened from the CLI session review (accordion analysis). The owner asked for it in the session.
- 2026-11-27: the owner answered the open questions in a survey (see Owner decisions). Status set to `ready-for-agent`.
- 2026-11-28: closed as wontfix by the owner and moved to `.scratch/outdated/`, so its feature could be archived.
