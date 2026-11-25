# 10: A Claude Code skill teaches agents the koko loop

**What to build:** A Claude Code skill at `skills/koko/SKILL.md` that teaches an agent to drive koko with the `koko` command. The bundle ships it and the install links it. This Issue also adds a smoke check for the CLI on the installed app and gives `docs/spec/cli.md` its final pass. No Swift behaviour changes, and `state.json` and `settings.json` keep their shape.

The skill teaches this loop:
1. Run `koko ping`. Stop and tell the owner on `not_running` (exit 69), on `trust` other than `"trusted"`, or on `ready: false`.
2. Run `koko state`. The desk is live only when `source` is `"live"`. With `"file"` it is the desk as koko last saw it, and the agent must not act on it.
3. Plan with stable selectors: window `key`, workspace `id:<n>` or number, zone `number`, variant `number` (from each workspace's `variants`) and display key. Skip windows with `leftAlone: true`, which `send` and `zone` refuse. `showingAll: true` means `zone` is refused until a `switch` ends show all. Choose a template by its `zones` in `koko templates`, and a variant by its `zones` and seated `apps` in `koko state`, not by name alone. Map the owner's name for a display ("the Dell") to its key with `displays[].name`.
4. Check the plan with `--dry-run`.
5. Act with `--if-rev` set to the revision just read. Each reply carries a new `revision`, and the next command passes that one.
6. On `revision_conflict` (exit 5), read `koko state` again and plan again. Never retry the same command unchanged.
7. Read `koko state` again to verify.

The skill's rules:
- Read `koko state` again after `template` or `variant`, because they mint new zone ids. Zone numbers stay the selector.
- On two displays, always pass `--display` to the commands that take it (`switch`, `delete`, `new`, `template`, `variant`, `save`). Quote the key (`'<uuid>#<index>'`), because a `#` at the start of a shell word starts a comment.
- Prefer `send --window` and `zone --window`. The forms without `--window` act on the window koko last saw focused on the focused display. That can be the agent's own terminal, and it is never "the window the agent means".
- `focusOnly: true` in a `switch` reply means another display shows that workspace. Focus moved there, and no window moved.
- No command launches an app (D2). Arrange only windows that are already open, and tell the owner which app to open when one is missing.
- `delete` needs `--yes`. No command needs the agent to ask the owner first (roadmap decision 11, which supersedes D4).
- Nothing keeps the agent's own terminal on screen. A command may park it. The owner gets it back with a hotkey (D5).
- The verify gap: a reply means koko wrote the new state, not that the windows landed. Effects are not awaited, and a window left at its park point appears nowhere in `koko state`.
- The exit codes (0, 1, 2, 3, 4, 5, 69) and the error codes, and how to use an error's `choices` to pick a valid selector.
- `ping`, `state` and `templates` always print JSON and take no `--json`.

Do not copy D2, D4, D5 or roadmap-decision tags into SKILL.md: an agent reading the shipped skill cannot look them up. State each rule in plain words.

The skill names the settings an agent needs. It shows them as an example and edits no settings file:
- an allow rule for the command, `Bash(koko *)` (equivalent to `Bash(koko:*)`);
- when the session is sandboxed, the socket path in `sandbox.network.allowUnixSockets`.

Install:
- `scripts/bundle.sh` copies `skills/koko/` to `Contents/Resources/skills/koko/` in the bundle.
- `scripts/install.sh` links `${CLAUDE_CONFIG_DIR:-$HOME/.claude}/skills/koko` to the installed copy (`$installed/Contents/Resources/skills/koko`), as it links `~/.local/bin/koko`, and prints the full link path. When that path exists and is not a link, it warns and skips.

`scripts/smoke/cli.py`, run as `scripts/smoke.sh cli`, checks the CLI on the installed app:
- `ping` answers, and `state` is live;
- a switch to another workspace and back moves the desk;
- an unknown workspace exits 3;
- `--dry-run` moves nothing;
- a stale `--if-rev` exits 5;
- `new`, `rename`, `delete --yes`, `template`, `zone --window` and `send --window` each do what their reply says.

`docs/spec/cli.md` gets its final pass, with a command index.

**Files:** skills/koko/SKILL.md, scripts/bundle.sh, scripts/install.sh, scripts/smoke.sh, scripts/smoke/cli.py, docs/spec/cli.md, docs/spec/README.md

**File notes:** New files: `skills/koko/SKILL.md`, `scripts/smoke/cli.py`.

**Blocked by:** 05, 06, 07, 08, 09

**Status:** resolved

**Notes:**
- Spec: `.scratch/cli-evolution/spec.md`, sections Solution, Contract (Commands, the selectors, Reply, exit codes, Busy states, `koko ping`, `koko state`, Socket) and Implementation Decisions (No launches, No ask rule, Focus, Verify gap). The archived plan's agent surface is at `.scratch/archive/cli-control/spec.md:36-37`. It is input only. Its wording of the allow rule is superseded by `Bash(koko *)`, which is what the permission dialog writes, and its "main display only" premise is out of date.
- Issues 11-15 run after this one (owner answer, second round). Each adds its own commands and rules to the skill and to `docs/spec/cli.md`'s command index, so this Issue covers only the commands of Issues 01-09.
- Line numbers are from main at e4cd69e. Issues 01-09 edit some of these files first (Issue 01 rewords `scripts/install.sh:79`, and every Issue grows `docs/spec/cli.md`). Find the code by the names given if it moved.
- Owner question with a default: the skill ships in the bundle and is linked into the user's skills folder. The link points at the bundle, not the repo, for two reasons. The skill then always matches the installed binary's commands. And a folder at the repo root (`skills/`, not `.claude/skills/`) never loads as a project skill in sessions in this repo.
- Write the skill with the writing-for-agents skill. Keep it short and imperative, with exact commands. Frontmatter has `name: koko` and a `description` that says when to use it: arranging windows, workspaces, zones or displays of koko spaces on this Mac. Use the glossary's terms: Workspace (`GLOSSARY.md:9`), Zone (`:51`), Template (`:63`), Seat (`:67`), Variant (`:103`), Display (`:109`), Read model (`:263`), and Revision, Reply, Dry run and Command socket as Issues 01-04 add them.
- The worked example: two displays, arranging workspace 2 with Halves and two windows. Show every command with its flags:
  1. `koko ping`, then `koko state`. Note the revision, the two display keys, workspace 2's `id`, and the `key` of the two windows.
  2. `koko switch 2 --display '<key of the second display>' --dry-run --json`, then the same with `--if-rev <rev>`. Then show what a `focusOnly: true` reply means here.
  3. `koko template Halves --display '<key>' --if-rev <rev>`, then `koko state` again, because the zone ids changed.
  4. `koko send 2 --window <key A> --if-rev <rev>` and `koko send 2 --window <key B> --if-rev <rev>` for windows that are not yet in workspace 2.
  5. `koko zone 1 --window <key A> --if-rev <rev>` and `koko zone 2 --window <key B> --if-rev <rev>`.
  6. `koko state` to verify. Check that both windows are in workspace 2 with `placement` `zone` and zones 1 and 2. Then state the verify gap.
  Copy every command and flag from `docs/spec/cli.md` as Issues 05-09 left it, not from this list. Where they differ, `docs/spec/cli.md` wins. Say so in a Comment.
- Settings, checked on 2026-11-23:
  - The settings reference lists `sandbox.network.allowUnixSockets` ("List Unix socket paths sandboxed commands can use on macOS", any settings file): https://code.claude.com/docs/en/settings-reference#sandbox-network-allowunixsockets. It also lists `sandbox.network.allowAllUnixSockets`. cli-control `discovery.md:71` confirmed the key on 2026-11-19.
  - The permissions page says `Bash(ls:*)` matches the same commands as `Bash(ls *)`, and the permission dialog writes the space form: https://code.claude.com/docs/en/permissions.
  - Check both pages again before writing, and link them from the skill.
  - Neither page says whether `allowUnixSockets` expands `~`. The example uses the absolute path `/Users/<you>/Library/Application Support/dev.diegorv.koko-spaces/socket/koko.sock`. Use `~` only if the sandboxing page (https://code.claude.com/docs/en/sandboxing) says it expands.
  - Do not edit the owner's settings files (`~/.claude/settings.json`, `.claude/settings.json`).
- `scripts/bundle.sh:14-19` assembles the app. Add the copy there, after the binaries and before the `codesign --remove-signature` lines (`:20-22`): `mkdir -p "$app/Contents/Resources/skills"` and `cp -R skills/koko "$app/Contents/Resources/skills/koko"`. The resources must be in place before `scripts/install.sh:35-37` signs the app, because `codesign` seals `Contents/Resources` and `--verify --strict` fails on a file added later. That is why `install.sh` never copies the skill itself.
- `scripts/install.sh:70-76` links `~/.local/bin/koko`. Add a second block after `:80` in the same shape: `skills_dir="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/skills"`, `mkdir -p "$skills_dir"`, the not-a-link check with a warning on stderr (`warning: $skills_dir/koko exists and is not a link; the koko skill is not linked`), else link and echo `linked <full link path> -> <target>`. The link follows `CLAUDE_CONFIG_DIR` as the shell that runs `install.sh` sees it. When the owner's Claude Code uses a config folder that is not exported in that shell, the link lands in `~/.claude/skills` and the skill never loads; the printed path lets the spec's Release gate check this. Use `ln -sfn`, not `ln -sf`. With `-n`, a link that already points at a folder is replaced. Without it, BSD `ln` creates a new link inside that folder. Update the header comment at `:3` to name the skill link.
- `scripts/smoke.sh:6-17` is the usage text. `:30` prints it with `sed -n '6,17p'`. Add a `cli` line before `teardown`, and change the range to `'6,18p'`. The validation at `:29` accepts any `<check>` whose `scripts/smoke/<check>.py` exists, so it needs no edit once `cli.py` exists. Run `scripts/smoke.sh nope` after the change to confirm that the usage ends at `teardown`. If `cli` needs more than `:19-24` lists, add it to that list.
- `scripts/smoke/cli.py`:
  - Follow the other checks: a module docstring that says what it drives, `import os, sys; sys.path.insert(0, …)` then `import kk` (as in `scripts/smoke/zones.py:9-10`), `kk.check(ok, label)` for each assertion and `kk.finish()` at the end (`scripts/smoke/kk.py:76-84`), and `kk.wait` for polling (`:194`), never a fixed sleep as the assertion.
  - Find the binary as `kk.koko_state()` does (`KOKO_CLI`, `kk.py:29-30`, `:119-123`). Run each mutation as `koko … --json` with `subprocess.run(…, capture_output=True, text=True)` without `check=True`, and read the exit code and the parsed reply. `ping`, `state` and `templates` take no `--json`: run them plain, because their output is always JSON and `--json` is a usage error on them.
  - Use setup's windows (`kk.role("doc")` for Terminal and `kk.role("free")` for Chrome, both in HOME; `kk.roles()`, `kk.py:183-191`, `:455-462`; roles listed at `scripts/smoke/setup.py:1-13`), so it needs `scripts/smoke.sh setup` first. Map a window's CoreGraphics id to its `koko state` key through `state.json`'s `windows` map, as `kk.workspace_of` does (`kk.py:170-180`), and check that the key is in `koko state`'s `windows[].key`.
  - Act on the main display, and pass `--display main` to every command that takes one.
  - Precondition: at the start, after `kk.roles()`, check that `koko state` shows HOME as `activeWorkspace` on the main display. If not, print a message saying to run `scripts/smoke.sh setup` and switch the main display to HOME, and exit 2 before any change.
  - Keep the owner's layouts as they are. Run `new --name 'smoke cli' --display main` first, and use that new workspace for `rename`, `template`, `send --window` and `zone --window`. At the end, send the doc window back to HOME with `send <HOME> --window <key>`, run `delete id:<n> --yes --display main` and check that HOME is shown on the main display again. Never apply a template to HOME, OTHER or EMPTY.
  - The unknown-workspace case uses a name that no workspace has, and checks exit 3 and `error.code == "no_such_workspace"`.
  - The stale-revision case: read revision R, make a switch that moves it (to OTHER), then `switch <HOME> --display main --if-rev R` exits 5 with `revision_conflict`. Then run `switch <HOME> --display main` without `--if-rev`, so HOME is shown again before `new`.
  - The dry-run case: `switch <OTHER> --display main --dry-run --json` replies `changed: true`, and afterwards `koko state` shows the same `activeWorkspace` on the main display and the same `revision`.
  - Back up `settings.json` at the start, because `zone` records seats. Restore it byte for byte at the end, in a `try/finally` so a failed check still restores it. The owner's hand checks do the same (daily-workflow-gaps Issue 17's manual check).
  - The check moves real windows: the docstring and the usage line say to run it when the Mac is not in use (`scripts/smoke.sh:22-24`). The usage line also says to run `scripts/smoke.sh setup` first, because `kk.role` exits 2 without setup's windows. Never close or quit an app it did not open. Do not run it in this Issue. Issue 11 item 8 runs it.
- `docs/spec/cli.md` final pass. Follow the file shape in `docs/spec/README.md:11-40` (behaviours with tags and evidence lines, Not covered, Multiple displays, Fixed values, Divergences, Open points). Add:
  - a command index at the top: a table of each command, what it does, the Event it resolves to, the error codes it can give, and the Issue that built it;
  - every command and flag, the selectors, the reply, the exit codes, the socket, the file fallback of `koko state`, the verify gap, and the skill (where it lives, how it is installed, the settings);
  - `scripts/smoke.sh cli` as evidence, marked not yet run until the spec's Release gate records it.
  Its row in `docs/spec/README.md` (added by Issue 01, next to the `koko state` row at `:63`) says the CLI drives the running app and changes the desk, and its counts follow the README's columns.
- No Swift behaviour changes here, so no test comes first. The checks are `bash -n scripts/install.sh scripts/bundle.sh scripts/smoke.sh`, `python3 -I -m py_compile scripts/smoke/cli.py`, `scripts/bundle.sh` (a real run, then `ls .build/koko.spaces.app/Contents/Resources/skills/koko/SKILL.md`), and the full suite. Do not run `scripts/install.sh`: only the owner runs it (its header, `:4`).
- `py_compile` writes `scripts/smoke/__pycache__/`, which already exists. Do not commit it.

- [x] Test first: does not apply. This Issue changes no Swift behaviour. In its place: `bash -n scripts/install.sh scripts/bundle.sh scripts/smoke.sh` and `python3 -I -m py_compile scripts/smoke/cli.py` pass, and the results are recorded in Comments.
- [x] `skills/koko/SKILL.md` exists with frontmatter (`name`, `description`), the seven steps of the loop, every rule listed in What to build, the settings example with both links, and the worked example. Every command and flag in it is in `docs/spec/cli.md`'s command index, checked one by one and recorded in Comments.
- [x] `scripts/bundle.sh` copies the skill to `Contents/Resources/skills/koko/`. A real `scripts/bundle.sh` run leaves `SKILL.md` there.
- [x] `scripts/install.sh` links `${CLAUDE_CONFIG_DIR:-$HOME/.claude}/skills/koko` to the installed copy with `ln -sfn`, prints the full link path, warns and skips when the path exists and is not a link, and its header names the link.
- [x] `scripts/smoke/cli.py` covers every case in What to build, checks that HOME is shown on the main display before any change, switches back to HOME after the stale-revision case, uses only setup's windows and the workspace it creates, and restores `settings.json` byte for byte in a `finally`. `scripts/smoke.sh` lists `cli` in its usage, and `scripts/smoke.sh nope` prints the usage through `teardown`.
- [x] `docs/spec/cli.md` has a command index and covers every command, the selectors, the reply, the exit codes, the socket, the fallback, the verify gap and the skill. Its row in `docs/spec/README.md` says the CLI changes the desk.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-23, branch `issue/10-a-claude-code-skill-teaches-agents-the-koko-loop`, build step:
  - Syntax checks: `bash -n scripts/install.sh scripts/bundle.sh scripts/smoke.sh` exit 0; `python3 -I -m py_compile scripts/smoke/cli.py` exit 0 (`__pycache__/` not committed). `scripts/smoke.sh nope` prints the usage from `# Usage:` through the `teardown` line and exits 64.
  - `scripts/bundle.sh`, a real run: exit 0, and `.build/koko.spaces.app/Contents/Resources/skills/koko/SKILL.md` exists and matches `skills/koko/SKILL.md` (`cmp`). An ad hoc signed copy of that bundle (`codesign --force --sign -` on `koko`, then the app) passes `codesign --verify --strict`, so the resources are sealed before `install.sh` signs. `scripts/install.sh` was not run (owner only). `scripts/smoke.sh cli` was not run (Issue 11 item 8 / release gate item 9).
  - Settings pages checked again on 2026-11-23: the permissions page says `Bash(ls:*)` matches the same commands as `Bash(ls *)` and the dialog writes the space form; the settings reference lists `sandbox.network.allowUnixSockets`; the sandboxing page states `~` expansion for `sandbox.filesystem.*` and credential paths only, so the skill's example uses the absolute socket path.
  - Every command and flag in `skills/koko/SKILL.md` checked one by one against `docs/spec/cli.md`'s command index: `koko ping`, `koko state`, `koko templates`, `koko switch` (`--display`), `koko send` (`--window`), `koko zone` (`--window`), `koko template` (`--display`), `koko variant` (`--display`), `koko new` (`--name`, `--display`), `koko rename`, `koko delete` (`--yes`, `--display`), `koko save` (`--overwrite`, `--display`), `koko show-all`, `koko --help`, and the shared `--dry-run`, `--if-rev`, `--json`: each is in the index.
  - Where the Issue's worked-example list and `docs/spec/cli.md` differ, `docs/spec/cli.md` wins: the example passes `--json` on every command that changes the desk, because without it a success prints nothing and the next `--if-rev` could not be read from the reply.
- 2026-11-23, branch `issue/10-a-claude-code-skill-teaches-agents-the-koko-loop`, deliver step:
  - Changed: `skills/koko/SKILL.md` (the koko loop skill), `scripts/bundle.sh` (copies the skill into the bundle), `scripts/install.sh` (links the skill into the Claude config dir), `scripts/smoke/cli.py` and `scripts/smoke.sh` (cli smoke check), `docs/spec/cli.md` and `docs/spec/README.md`.
  - Fixes from round 1: removed the false re-switch remedy from SKILL.md; the template smoke check applies "60 / 40" and asserts the old zone ids are gone; the `finally` restores settings, relaunches koko and verifies byte for byte; a missing settings.json is removed again. koko-state.md follow-up left for the ledger.
  - Tests: `swift test` exit 0 (378 tests in 44 suites, 1054 tests in 79 suites) at b0c2a59; `swift build --build-tests` and `scripts/lint.sh` exit 0.
  - Reviews: round 1 CHANGES_REQUESTED, round 2 APPROVED, round 3 APPROVED.
