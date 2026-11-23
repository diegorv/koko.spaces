# 11: Owner's check of the CLI on the machine

**What to build:** Nothing is built. The owner checks the installed CLI on his Mac and records the results in Comments. Agent tests cannot check real windows, permissions, displays or Raycast (SW-24), so these checks are done by hand on the installed app. They cover what Issues 01-10 left to the machine. Run every item with the same installed commit, and record that commit and the date in Comments.

1. Socket and ping. `ls -ld` on the `socket` folder shows `drwx------` (0700). `ls -l` on `koko.sock` shows `srw-------` (0600). `koko ping` answers.
2. Raycast. Set up two script commands. One calls `~/.local/bin/koko switch 2 --display main` and the other calls `koko zone 1`. Each acts within a second and shows nothing on success. Record whether Raycast's PATH finds `koko` without the full path.
3. Arrangement A (MacBook main, AW2724HF above). Run `koko switch <n> --display <key>` once on each display. With no `--display`, the command follows the focused display. A switch to the workspace the other display shows replies `focusOnly: true`.
4. Arrangement B, then with the lid closed (the AW alone). `koko state` lists the displays, and `--display 1` follows the main display.
5. Quit koko. `koko --help` works, `koko ping` exits 69, `koko state` prints `source` `file`, and the socket file is gone. Relaunch koko, and `koko ping` answers.
6. Trust. Do a cold start before the Accessibility grant, or revoke the grant. `koko ping` shows `trust` untrusted (or `revoked` when the grant is taken away while koko runs), and `koko switch 2` exits 4.
7. Busy. While a window is being dragged, `koko switch 3` from a second terminal exits 4 with `busy`.
8. Smoke. `scripts/smoke.sh setup`, then `cli`, `desk_check` and `teardown`, each pass, in that order. `cli` needs setup's windows and HOME shown on the main display.
9. Skill. First confirm that the skill link `scripts/install.sh` printed is in the config folder the owner's Claude Code uses, and that the new session lists the koko skill. Record the link path in Comments. Then a fresh Claude Code session with the skill installed arranges a workspace using only `koko` commands. It reads the state, does a dry run, applies a variant, places a window by key and verifies the result. The transcript shows `--dry-run` and `--if-rev`, no synthesised hotkeys and no app launched.
10. Bar. The bar still updates when the CLI switches a workspace, because `deskChanged` is unchanged.

Back up `settings.json` first and restore it byte for byte at the end, because `zone` records seats. Never close or quit Herdr or T3 Code. Quit only apps the check launched, and close only windows it opened.

**Files:** .scratch/cli-evolution/issues/11-owners-check-of-the-cli-on-the-machine.md (Comments), plus one new follow-up Issue in .scratch/cli-evolution/issues/ per failure. No source, test, script or docs file changes.

**Blocked by:** 10

**Status:** ready-for-human

**Notes:**

- Spec: `.scratch/cli-evolution/spec.md`, sections Testing Decisions (the owner's check), Contract (Commands, Display selector, Reply, Error codes and exit codes, Busy, `koko ping`, `koko state`, Socket) and Out of Scope. `docs/spec/cli.md` (Issues 01-10) is the reference for what each command must print. Where it and this Issue disagree, record what was seen and say which one was wrong.
- Line numbers are from main at e4cd69e, before Issues 01-10. Find code by its name if it has moved.
- Ready-for-human (SW-24). relay-lite turns every Status other than resolved or wontfix into a todo row, so ready-for-human does not hold this Issue back on its own. Stop the relay run after Issue 10. An agent running on the owner's Mac may run items 1, 3, 5, 8 and 10 when the owner asks, as earlier hand checks did (daily-workflow-gaps Issue 12, Comments). Items 2, 4, 6, 7 and 9 need the owner's hands: Raycast, the lid, System Settings, a real drag and a new Claude Code session.
- Order. Items 1-5 can run as soon as Issue 04 is installed (socket, `ping`, live `state`, `switch`). Item 2's `koko zone 1` needs Issue 05. Items 8 and 9 need Issue 10 (`scripts/smoke/cli.py` and the skill). Record each item's commit when it differs from the others.
- MVP 03 Issue 17 (the two-display hand check, `.scratch/mvp-03-multi-display/issues/17-two-display-hand-check-and-spec.md`) uses the same arrangements and is still todo (`.scratch/mvp-03-multi-display/ledger.md:54`). If it has not run yet, the owner may run the two checks together. Its lid and unplug checks (`:34-35`) are not yet checked by hand, and items 3-4 here exercise those same paths. Its Results stay in its own file. Do not write them here.
- The owner's displays (`docs/decisions/mvp-03-scope.md:7-12`):
  - arrangement A: the MacBook Air main at (0,0), 1470×956, with the AW2724HF above at (-242,-1080), 1920×1080;
  - arrangement B: the AW2724HF main at (0,0), with the MacBook below at (242,1080);
  - lid closed: the AW2724HF alone, as main.
- Paths. koko's folder is `~/Library/Application Support/dev.diegorv.koko-spaces/`, built from `URL.applicationSupportDirectory` plus the bundle id (`Sources/KokoPlatform/RuntimeState/LiveRuntimeStateFile.swift:16-18`). The CLI hard-codes the id at `Sources/KokoCLI/KokoCLI.swift:12`. The socket is `socket/koko.sock` in that folder (spec, Socket), and `settings.json` sits next to `state.json` (`Sources/KokoPlatform/Settings/LiveSettingsFile.swift:18`, `scripts/smoke/kk.py:28`). `scripts/install.sh:70-80` links `~/.local/bin/koko`.
- Settings backup. Before item 1, run `cp -p "$HOME/Library/Application Support/dev.diegorv.koko-spaces/settings.json" "$TMPDIR/koko-settings-before-cli-check.json"`. Restore it at the very end. koko keeps the settings in memory and writes the file on its own when seats or variants change, so first quit koko from its menu. Then copy the backup back, check that `cmp` prints nothing, and relaunch with `open ~/Applications/koko.spaces.app`. Record the `cmp` result in Comments.
- Before item 1, record three outputs: the installed commit, `koko --version`, and the `app` field of `koko ping` (its output is always JSON; `ping` takes no `--json`). If the two builds differ, the client prints a warning on stderr (spec, Reply). Rerun `scripts/install.sh` before going on.
- Item 1. Run `ls -ld "$HOME/Library/Application Support/dev.diegorv.koko-spaces/socket"` and `ls -l "$HOME/Library/Application Support/dev.diegorv.koko-spaces/socket/koko.sock"`. Then run `koko ping; echo "exit $?"`. The reply has `ok` true, `protocol` 1, `app`, `pid`, `ready`, `trust` and `revision`, and the exit code is 0.
- Item 2. Raycast's script-command format is a shell file with `# @raycast.schemaVersion 1`, `# @raycast.title …` and `# @raycast.mode silent` header comments. That format is from memory: check it against Raycast's script-command docs and the example in `docs/spec/cli.md` (Issue 04). Make the `zone` command call `koko zone 1` with no path, so it shows whether Raycast's PATH finds `koko`. If it does not, the docs already use the full path, so record it as information, not as a failure. Also try `koko switch 9 --display main` with no workspace 9, and record what Raycast shows for exit 3.
- Item 3. Read the display keys from `koko state` (`displays[].id`) and quote them in the shell: `koko switch 2 --display '<uuid>#0'`. A `#` at the start of a word starts a zsh comment. Running `koko` from a terminal moves the focus to that terminal, so test the default display with a delay: `sleep 3; koko switch 2 --json`. Within those 3 s, click a window on the AW. The reply's `display` is the AW's key, and only the AW switches. Then repeat with a click on the MacBook. For `focusOnly`, name the workspace the AW shows together with `--display main`. The reply has `focusOnly: true` and the AW's key as `display`, and no window moves. A plain focus-only switch is normally `changed: false` (Issue 04).
- Item 4. Switch to arrangement B with displayplacer or System Settings. `koko state` lists both displays, main first, and `koko switch 2 --display 1 --json` names the AW. With the lid closed, `koko state` lists only the AW, `--display 1` names the AW, and `--display 2` exits 3 with `no_such_display` and the connected keys as choices.
- Item 5. Quit koko from its menu: ⌘Q is disabled, and the quit goes through `applicationShouldTerminate` (`Sources/KokoSpaces/AppDelegate.swift:16`), which waits up to 3 s for restores (`Sources/KokoPlatform/Engine/Engine+Termination.swift:6`).
  - `koko --help` exits 0.
  - `koko ping` prints `koko: koko is not running` and exits 69.
  - `koko state` exits 0, its JSON has `source` `file` with null `revision`, `pid`, `trust` and `focusedDisplay`, and it writes one line on stderr.
  - `ls` on the `socket` folder shows no `koko.sock`.
  - Relaunch, then `koko ping` answers. Issue 01's `kill -9` check (a stale socket is replaced on relaunch) may be recorded here too.
- Item 6. The trust values are untrusted, revoked and trusted (`Sources/KokoCore/Trust/AccessibilityTrust.swift:5-9`). They live in `Engine.trust` (`Sources/KokoPlatform/Engine/Engine.swift:27`), which starts untrusted.
  - Cold start: quit koko, run `tccutil reset Accessibility dev.diegorv.koko-spaces` (what the setup window's reset does, `Sources/KokoPlatform/Setup/TCCAccessibilityEntryResetter.swift:18`), then launch. `koko ping` shows `trust` `untrusted` and `ready` false, because `isLaunched` stays false until the first trusted reading (`Sources/KokoCore/Workspace/WorkspaceState.swift:106`). `koko switch 2 --json` exits 4 with `not_trusted`.
  - Revoked: turn koko off in System Settings › Privacy & Security › Accessibility while it runs. `ping` shows `revoked`, and `switch` exits 4 with `not_trusted`.
  - Afterwards, grant the permission again and check that `ping` shows `trusted` and `ready` true.
- Item 7. In a second terminal, run `sleep 3; koko switch 3 --json; echo "exit $?"`. Within those 3 s, start dragging a window by its title bar, and keep holding until the reply prints. The command exits 4 with `busy`, because `state.drag` is not `.idle` (`WorkspaceState.swift:18`). After the drop, `koko state` shows the workspace unchanged except for the dropped window.
- Item 8. `scripts/smoke.sh` lists its checks at `:6-17` and validates the name at `:29-30`. Issue 10 adds `cli` to both. Run `setup` before `cli`: `cli.py` exits 2 without setup's windows or when HOME is not shown on the main display. The smoke checks move real windows and synthesise keys, so run them while the Mac is not in use. If `cli.py` keeps its own `settings.json` backup, the backup in these Notes still applies.
- Item 9. Before the session starts, the owner adds `Bash(koko *)` to the allow list himself. When sandboxed, he also adds the socket path to `sandbox.network.allowUnixSockets` (Issue 10's skill names both). Check the `linked …` line `scripts/install.sh` printed: the link must be in `$CLAUDE_CONFIG_DIR/skills` (or `~/.claude/skills` when Claude Code uses the default folder), the folder the owner's Claude Code reads. If it landed in another folder, rerun `install.sh` with `CLAUDE_CONFIG_DIR` exported, and record both paths. Start the session from a folder outside this repo, so that the linked user skill loads and no project skill does. Ask it to arrange one workspace, for example "with the koko skill, put workspace 2 on the MacBook in variant 1 and put the Chrome window in zone 1". Save the transcript's path or excerpt in Comments. Check four things:
  - every desk action is a `koko` command;
  - `--dry-run` appears before the first change;
  - each mutation carries `--if-rev` with the revision just read;
  - no `osascript`, `key code`, `open -a`, `open koko://` or drag helper appears, and no app was launched (D2).
- Item 10. The bar's push is the `dev.diegorv.koko-spaces.deskChanged` notification (`Sources/KokoPlatform/BarSnapshot/LiveDeskChangeNotifier.swift:8`). It is posted after `snapshot.json` is written (`Sources/KokoPlatform/Engine/Engine+RuntimeState.swift:102-118`). After `koko switch 2 --display main`, the MacBook's sketchybar pill changes within a second and `snapshot.json` changes. A `--dry-run` switch changes neither.
- A failure gets its own Issue, numbered after the last one in `.scratch/cli-evolution/issues/`, with Status needs-triage. Use the template of this folder's Issues. Its What to build quotes what was seen: the command, the reply, the exit code, the arrangement and the commit. Link it from this Issue's Comments. Do not fix code inside this Issue.

**Test first:**
- A hand check changes no code, so SW-20 has no test to write first. Before running each item, write its command, the expected exit code and the expected output in Comments, as given in What to build and Notes. A result that differs is recorded as a failure, not explained away.

- [ ] Test first (SW-20): for each of items 1-10, Comments states the expected result before the item is run, then what was seen.
- [ ] Results for items 1-10 are recorded in Comments. Each item has the date, the installed commit, the arrangement where it matters, and pass, fail or not checked with what was seen.
- [ ] Item 2 records whether Raycast's PATH finds `koko` without the full path.
- [ ] Each failure has its own follow-up Issue in `.scratch/cli-evolution/issues/`, linked from Comments, before this Issue is resolved.
- [ ] `settings.json` is restored byte for byte (`cmp` prints nothing), and Comments says so. Herdr and T3 Code were never closed or quit, and only apps and windows the check opened were closed.
- [ ] No file outside this Issue file and the follow-up Issue files changes.
- [ ] The typecheck check and the full suite pass on the installed commit.

## Comments
