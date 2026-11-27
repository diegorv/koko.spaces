# 01: The koko skill and help pages cover what the session tripped on

**What to build:** Text only, no behaviour change. In the 2026-11-27 session (see `../spec.md`) an agent following `skills/koko/SKILL.md` tripped nine times on things the skill does not say. One skill claim is also wrong against the code. Write the minimum text that would have avoided each trip, using the writing-for-agents skill and the glossary's terms ("short and imperative, with exact commands", `.scratch/archived/cli-evolution/issues/10-*.md`). This Issue covers only behaviour that exists today. Each later Issue adds its own skill lines.

**Files:** skills/koko/SKILL.md, Sources/KokoCore/ReadModel/KokoCommandHelp.swift, docs/spec/cli.md

**Blocked by:** none

**Status:** resolved

**Notes:**

- The sentences below are proposals from the analysis. Tighten them, and check each one against the code before writing it.
- **1. `activeWorkspace` is an id.** Add to the display bullet (`SKILL.md:22`) and to the `state` help page: "`displays[].activeWorkspace` is the workspace's id, not its number: find the workspace whose `id` equals it and read its `number` and `name`. After `renumber` the two differ. Likewise `windows[].zone` is a zone id: its number is `zones[].number` of the zone with that id."
- **2. Accordion.** "No command marks or clears an accordion. A zone is an accordion only through a template or variant that carries one (`accordion` in `koko templates` or `variants[].zones[]`): apply it with `koko template` or `koko variant`. Otherwise tell the owner to mark it in build mode." Replace this line when Issue 09 ships.
- **3. Display words.** "'This Mac', 'the laptop' or 'built-in' means the display whose `name` contains 'Built-in'; 'external' means any other. `isMain` is the menu-bar display, not always the laptop. When the names do not settle it, ask." Also fix the help's ordinal wording: "1-n in the order of `koko state`'s `displays` (main first)".
- **4. Owning vs showing.** "A display shows one workspace at a time. 'Workspaces 2 and 3 on the Dell' means they alternate there: run `koko prefer <ws> '<key>'` for each, and say what `prefer` does and does not steer (a move's fill, a `--switch` rule; never a plain switch). Never try to show two at once." Revisit when Issue 11 is decided.
- **5. Parked or on screen.** "A window is on screen only when its workspace's `id` is some `displays[].activeWorkspace` (its `zones[].display` is non-null). Otherwise it is parked, and its `display` is the display it was last on." Replace this line when Issue 05 ships.
- **6. A move can mint a workspace.** "Before a `move-workspace` of a workspace another display shows, dry-run it and tell the owner what the other display will show (`messages`, ' (new)'). Use `swap` when the owner wants the two exchanged."
- **7. Reading the log.** "koko's log: `/usr/bin/log show --last 10m --info --predicate 'subsystem == \"dev.diegorv.koko-spaces\"'`. Use the full path: zsh has a `log` builtin. Add `AND category == \"events\"` for the event lines only." Issue 02 changes which levels persist: update the command there.
- **8. State and screen disagree.** Add a short "When the screen differs" section: read `koko state` again and compare `revision`; map each `displays[].activeWorkspace` through `workspaces[].id`; check `showingAll`; read the log for `effect not carried out`; report what koko recorded against what the owner sees; never re-run commands to "fix" it.
- **9. Renumber renames default names.** Append to `SKILL.md:45`: "A default name follows its number: 'Workspace 5' renumbered to 2 becomes 'Workspace 2', and the other workspace is renamed to match. Read names again too."
- **Arrangement recipe** (from the ergonomics analysis): template, then `koko seat <bundle> <n>` for each app, then `send` (a seated app lands in its zone even into a hidden workspace), then show. Say that a `revision_conflict` mid-plan means reading the state again, and that the plan can go on with the new revision when the parts it uses are unchanged.
- **Wrong claim, `SKILL.md:18`:** "`id:<n>` is the only way to reach a workspace with no number". `CommandResolver.workspace` (`:1004-1013`) also matches names case-insensitively, and `SKILL.md:61` says so. Proposed: "Prefer the number or `id:<n>`. A name also works, but it can be ambiguous, and a default name changes on `renumber`."
- Check while there: `SKILL.md:101` lists `path_too_long` under exit 69, and the help's protocol page does not. Make them agree with `CommandErrorCode`.

- [ ] Each of the nine items and the recipe has its text in SKILL.md, and in the matching help page where one exists. A review checks each sentence against the code it describes.
- [ ] `SKILL.md:18` no longer says `id:<n>` is the only way to reach a workspace.
- [ ] `KokoCommandHelpTests` pass. Where a help page changed, its expected text is updated in the same change and named in the Comments.
- [ ] The full suite passes.

## Comments

- 2026-11-27: opened from the CLI session review (skill text analysis).
- 2026-11-27: help pages changed: `state` (ids, on screen or parked), the display paragraph of `switch`, `move-workspace`, `swap`, `new`, `delete`, `focus-display` and `prefer` ("1-n in the order of koko state's displays (main first)"), `move-workspace` (dry run, swap), `renumber` (the other default name), `prefer` (a plain switch never reads it) and `protocol` (exit 69 lists the socket path too long). Expected text in `KokoCommandHelpTests`: `display scoped help keeps the required selector explicit`, `command help retains the operational constraints` and `protocol and modes are separate offline topics`. Items 2, 7, 8 and the recipe have no help page. `path_too_long` is not a `CommandErrorCode` case (the client decides it, like `not_running`); SKILL.md and `docs/spec/cli.md` already listed it. The tests were not run here: Santa denies `swiftpm-xctest-helper` ("Blocked Path Regex"); the help text was checked against the built `koko` instead.
- 2026-11-27: delivered by hand, merged as 05455b5 after the full suite passed on the worktree (Swift 1303 tests, bun 597 tests, typecheck with bun 1.4.5). The deliver run had failed only on the typecheck, because the bun on this Mac was 1.3.14.
