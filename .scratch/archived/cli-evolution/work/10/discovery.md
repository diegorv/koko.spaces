# Issue 10 discovery: a Claude Code skill teaches agents the koko loop

No Swift changes. Docs, shell scripts and one Python smoke check.

## Files that change
- `skills/koko/SKILL.md` (new): frontmatter `name: koko`, `description`; the seven-step loop, the rules, the settings example (both doc links), the worked example. Commands and flags copied from `docs/spec/cli.md` and `KokoCommand.help` (`Sources/KokoCore/ReadModel/KokoCommand.swift:15-28`).
- `scripts/bundle.sh:19-20`: `mkdir -p "$app/Contents/Resources/skills"` and `cp -R skills/koko ...` after the binaries, before `codesign --remove-signature` (so `install.sh:35-37` seals it).
- `scripts/install.sh:3` header names the skill link; new block after `:80`: `skills_dir="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/skills"`, not-a-link warning, else `ln -sfn` and `linked <path> -> <target>`.
- `scripts/smoke.sh:6-17`: `cli` usage line before `teardown`; `:30` range `6,18p`.
- `scripts/smoke/cli.py` (new): the checks of What to build, on the main display, with setup's doc window and a workspace it creates.
- `docs/spec/cli.md`: command index at the top; sections for the verify gap and the skill; Not covered, Multiple displays, Divergences, Open points per `docs/spec/README.md:33-40`; `scripts/smoke.sh cli` as evidence, not yet run.
- `docs/spec/README.md:64`: the koko CLI row (says the CLI changes the desk; new counts).
- Issue file Comments: syntax-check results and the one-by-one command check.

## Plan
1. bundle.sh + install.sh -> `bash -n`, real `scripts/bundle.sh` run, `ls .build/koko.spaces.app/Contents/Resources/skills/koko/SKILL.md`.
2. smoke.sh + cli.py -> `bash -n`, `python3 -I -m py_compile`, `scripts/smoke.sh nope` ends at `teardown`.
3. SKILL.md -> each command/flag checked against the cli.md index.
4. cli.md + README row.
5. Typecheck (`swift build --build-tests && scripts/lint.sh`). The full suite is deliver's.

## Prior art
- `scripts/smoke/zones.py:9-10` header/imports; `kk.check`/`kk.finish` (`kk.py:76-84`), `kk.wait` (`:194`), `kk.role` (`:455`), `kk.roles` (`:183`), `kk.workspace_of` for the CG id -> key map (`:170-180`), `kk.KOKO_CLI` (`:29-30`), `kk.SETTINGS` (`:28`).

## Risks
- cli.py is never run here (Issue 11 item 8 runs it): written against the documented reply shapes only.
- `rename`/`template` on the created workspace write `settings.json` (variants): restored byte for byte in `finally`.
- A template apply restores zoned windows; the created workspace holds only the doc window after `send --window`, so no owner window moves.

## Defaults taken
- `allowUnixSockets` example uses the absolute path `/Users/<you>/Library/Application Support/dev.diegorv.koko-spaces/socket/koko.sock`: the sandboxing page (checked 2026-11-23) states `~` expansion only for `sandbox.filesystem.*` and credential paths, not for `allowUnixSockets`.
- `Bash(koko *)` confirmed on the permissions page (2026-11-23): `:*` is equivalent; the dialog writes the space form.
- cli.py's template is `Halves` (two zones, so `zone 1`/`zone 2` exist); `zone --window` puts the doc window in zone 2 and checks `placement == "zone"` and the zone id of `zones[number==2]`.
- `koko-state.md`'s stale "Not covered" line about changing the desk is outside the Issue's file list: left, noted in the report.
