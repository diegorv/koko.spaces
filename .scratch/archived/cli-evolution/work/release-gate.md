# Release gate: cli-evolution

The checks of the spec's [Release gate](../spec.md#release-gate), run on 2026-11-24. The agent (a Claude Code session on the owner's Mac) ran each item. The owner's hands were used only for item 4's lid and item 6's Accessibility switch. Where the spec says "click", the agent used the e2e harness's `kh` (`e2e/.build/kh`, built by `bun run e2e:build`), and the item says so.

## Before item 1

- Installed commit: `c254f53` (main, "chore: version 0.5.0"), committed 14:31:28 -03. The installed binary `~/Applications/koko.spaces.app/Contents/MacOS/koko` was built at 14:32:14. The bundle records no commit, so the commit comes from the owner's install of main at c254f53. Later commits on main that day (f814208 onward) change docs and tests only, not the app.
- `koko --version`: `koko 0.5.0 (1)`.
- `koko ping`: `{"app":"0.5.0 (1)","ok":true,"pid":54095,"protocol":1,"ready":true,"revision":"54095:31","trust":"trusted"}`.
- `settings.json` backed up at 14:39:08: `cp -p` to `$TMPDIR/koko-settings-gate-backup.json`, `cmp` clean, sha256 `6ca1e68791cc1bca1f59d566502f534294408324daa003fd902a42a310e8f198`.
- The desk at the start: the AW2724HF main at (0,0), the MacBook at (-1470,885) (neither A nor B). Google Chrome was running. With the owner's OK, the agent quit it (`osascript … quit`, 14:47:22) and set the arrangements with `displayplacer`.

## Result

Every item that was run passes: 1, 3, 4, 5, 6, 7, 8, 9 and 10. Item 2 was removed by the owner. No follow-up Issue was filed. The observations under item 7 are about the e2e harness's `kh`, not the CLI, and go to real-e2e Issue 07's probe run (P01, P07).

At the end (15:01:57): koko quit from its menu (AX press on "Quit"), `settings.json` differed from the backup (the checks wrote it), the backup was copied back with `cp -p`, `cmp` printed nothing, sha256 `6ca1e687…f198` as at the start, and koko relaunched trusted (pid 70402); `cmp` still clean after the relaunch. `state.json` was not restored (the gate does not ask for it). The gate's own leftovers were deleted before the end: workspaces 6 and 7 from item 7, smoke setup's workspace 6, the variants "halves" (from item 9's session) and "gate-v". The template "gate-tpl" lived only in `settings.json`, so the restore removed it.

## Items

### 1. Socket and ping: pass (14:47–14:48)

- `ls -ld socket/` → `drwx------`; `ls -l socket/` → `srw------- koko.sock`; `koko ping` exit 0.
- Quit from the menu: an AX press (`agent-desktop click`) on the status menu's "Quit" item. koko's process was gone, `socket/` was empty, and `koko ping` exited 69 ("koko is not running").
- `open -b dev.diegorv.koko-spaces` → ping answered (pid 24705). `kill -9 24705` left `koko.sock` behind, ping exited 69. Relaunch → ping answered (pid 24821, `revision 24821:1`), with a new `koko.sock`.

### 3. Arrangement A: pass (14:49)

- `koko switch 3 --display '48BEBDA8-…#0'` and back to 2 switched the AW; `koko switch 1 --display '37D8832A-…#0'` and back to 5 switched the MacBook. Each reply named the display it acted on, `changed: true`.
- Focus follow: `kh windows focus` on the MacBook's Terminal (focused display MacBook), then `sleep 3; koko switch 3 --json` with `kh windows focus` on GitHub Desktop (on the AW) during the sleep: the reply's display was the AW and the AW showed 3. The "click a window on the AW" was this AX focus, not a click: a desktop click would reveal the desktop here (`EnableStandardClickToShowDesktop` = 1).
- `koko switch 2 --display '37D8832A-…#0'` while the AW showed 2 → `changed: false`, `focusOnly: true`, `display` the AW.

### 5. koko closed: pass (14:48)

- With koko quit (item 1): `koko --help` exit 0; `koko ping` exit 69; `koko state` exit 0 with `"source": "file"`, no revision, and the stderr line "koko is not running, so this is the desk from …/state.json as koko last saw it".
- Running: `koko state` `"source": "live"`. `kh keys post ctrl+alt+cmd+3 --global` then `ctrl+alt+cmd+2` moved the revision 24821:1 → :2 → :3 (the AW showed 3, then 2). `kh windows focus` on GitHub Desktop, a window of the same display, left it at :3. The focus stood in for the click, for the reason given in item 3.

### 7. Busy states: pass (14:50–14:54)

Driven by `kh`, not by hand. The held window was a `KokoE2EWindow` (the suite's own native window) in workspace 2 on the AW, zone 25; `kh mouse drag --kind move --dwell-ms 5000` held it, and 2.5 s in a second process switched. koko's events log (`/usr/bin/log stream`, category `events`) was recorded for each run.

- During a drag, ⌃⌥⌘3 (`kh keys post --global`, 14:52:57): `hotkey switchToNumber 3` 170 ms after the post, the held window parked at (1677,-32), the AW showed 3. The drop changed nothing; back on 2 the window was in zone 25 at (-242,-996).
- During a drag, `koko switch 3 --json` (14:53:22): `changed: true`, exit 0; the held window parked at (1677,-32) and the drop left it there (`kh` reported `droppedFrame` (1677,-32)); back on 2 it was in zone 25 again. Same as the hotkey, as the spec says ("If a hotkey switches the desk while you hold a window, and the switch parks that window, the zones go away and the drop changes nothing", `docs/spec/zones-drag-and-snap.md`).
- Name prompt (14:54): ⌃⌥⌘N opened "New workspace" (`kh windows list --pid <koko>`); ⌃⌥⌘2 closed it; `koko switch 2 --json` closed it the same way (`changed: true`, exit 0). Both kept the new workspace (5 → 6 → 7 workspaces), as ⌃⌥⌘M does with the prompt open (`docs/spec/build-mode-and-templates.md`). The two workspaces were then deleted with `koko delete <n> --yes`.
- Harness observations, for real-e2e Issue 07 (not CLI failures):
  - `kh mouse drag`'s follow check (window within 2 pt of the cursor at step 3) refused 3 of 6 drags with `window_not_following` while its own timeline showed the window following one step behind: GitHub Desktop (−13/+8 against −18.8/+11.3) and once the native `KokoE2EWindow`. The drag then released at about 220 ms.
  - 2 of 4 ⌃⌥⌘3 posts made around a drag left no `hotkey` line and no switch (14:51:40, 14:53:34); every post away from a drag reached koko. And a `kh mouse drag` counted the other `kh` process's key post as owner input (`owner_input`, `hidIdleS` 3.2 < `sinceOwnPostS` 5.0) at its release.

### 8. Commands: pass (14:54–15:01)

`scripts/smoke.sh cli` (item 9) covered `switch` (unknown workspace exit 3, `--dry-run`, a stale `--if-rev` exit 5), `new`, `rename`, `template`, `send --window`, `zone --window` and `delete --yes`. The rest, on workspace 3 on the MacBook with the smoke's windows, `settings.json` compared with `cmp` around each dry run:

- `delete`: `delete 7 --yes --dry-run` kept 7 workspaces; `delete 6` without `--yes` exit 2 ("delete needs --yes"); `delete --yes` removed both.
- `variant 1 --dry-run` moved nothing and kept the revision; `variant 1` and `variant halves` rearranged the windows (`variant 1` also gathered the smoke's parked Chrome window, seated in Variant 1).
- `variant-rename halves gate-halves` (dry run left `settings.json` unchanged); a rename to `STACKED` refused, exit 4 ("variant STACKED exists"); `variant-delete` without `--yes` exit 2; its dry run left `settings.json` unchanged; deleting the active variant made Variant 1 active and arranged by it.
- `seat` / `unseat`: on a variant made for the check (`gate-v`, Halves), with Spotify's only window sent to hidden workspace 6: `seat com.spotify.client 2 --variant gate-v` moved no window (frame unchanged) and `koko state` showed `com.spotify.client` in `gate-v`'s zone 2 `apps`; the dry run left `settings.json` unchanged. `variant 1` then `variant gate-v` gathered the Spotify window from workspace 6 into zone 2 (735,87). `unseat` removed the seat. A first try with Finder gathered nothing, which is right: workspace 3 already had a Finder window, and a gather is only "for each seated app with no window in the workspace" (`docs/spec/cli.md`).
- `save gate-tpl`: the dry run left `settings.json` unchanged; the save listed it in `koko templates`; a second save refused, exit 4 ("template gate-tpl exists"); `--overwrite` succeeded; `save Halves --overwrite` refused, exit 4 ("a built-in template cannot be overwritten").
- Front window: with Chrome focused (`kh windows focus`), `zone 2 --dry-run` moved nothing, `zone 2` put it in zone 2 (735,87,735,803); `send 6 --dry-run` moved nothing, `send 6` parked it in workspace 6.
- `--window` on a window not in front: with the keyboard on Finder, `zone 2 --window 398` and `send 6 --window 398` (Spotify) moved Spotify and `kh windows focused` still named Finder after each.
- `show-all --dry-run` kept `showingAll: false`; `show-all` set it true; `zone --window` and `template` were refused during it, exit 4 ("show all is on"); `switch 3` left it.
- `focus 308` (GitHub Desktop on the AW) with the keyboard on a MacBook window: `changed: false`, `focusOnly: true`, exit 0; `kh windows focused` named GitHub Desktop and the focused display became the AW. koko logged `#80 focusWindow 308` then `activated`: macOS did not refuse the activation. The command ran from this agent's process, not a terminal on the MacBook.
- `move-workspace 3 --display <AW>` (the MacBook showed 3, the AW 2): the dry run moved nothing; the real one swapped them; `move-workspace 2 --display <AW>` swapped back; `move-workspace 6 --display <MacBook>` put hidden workspace 6 on the MacBook; the same again → `changed: false`.
- `rule-set dev.diegorv.koko-e2e.window 6` and `prefer 6 <MacBook>`: both dry runs left `settings.json` unchanged (`cmp`); after the real ones `koko rules` printed both, the Settings window (opened from the status menu's "Settings…") showed "KokoE2EWindow — Workspace 6" on its Apps page and "Workspace 6 — Built-in Retina Display" on its Displays page, read by `agent-desktop snapshot`. A new `KokoE2EWindow` window then opened in workspace 6, which came up on the MacBook. `rule-remove` and `prefer 6 --clear`: dry runs left `settings.json` unchanged; after the real ones `koko rules` listed neither.

### 9. Smoke and skill: pass (14:54–15:01)

- `scripts/smoke.sh setup` (14:54:49), `cli` (14:55:46, 41 checks), `desk_check` (14:55:57) and `teardown` (15:01:42) each printed "all passed" and exited 0. `cli` relaunched koko (pid 24821 → 50432) and restored `settings.json` byte for byte, as it says.
- The skill: `install.sh` linked `~/.claude/skills/koko` → `~/Applications/koko.spaces.app/Contents/Resources/skills/koko`. One fresh `claude -p` session (Opus 5.5, from an empty folder, tools limited to Skill, Read and Bash for `koko`, $0.57, 43 s) was asked: "On my MacBook screen, show workspace 3 and arrange it: the Finder window on the left half and the Spotify window on the right half. Check that it worked." Its transcript: it loaded the koko skill; ran `koko ping` and `koko state`, then `koko templates`; `switch 3 --display <MacBook> --dry-run`, then the switch with `--if-rev`; `variant-add halves --if-rev`; `template Halves --dry-run`, then with `--if-rev`; `zone 1 --window 397 --if-rev` and `zone 2 --window 398 --if-rev`; then read `koko state` to verify. No synthesised hotkey, no app launched, no other tool. It applied a variant by adding one and arranging it with a template, not with `koko variant <n>`.

### 10. Bar: pass (15:01)

- `koko switch 1 --display main` on the MacBook: sketchybar's pills repainted (`sketchybar --query space.N` and `space.N.bracket`: the highlight, border `0xffc4a7e7`, moved from pill 3 to pill 1) and `snapshot.json` `active` went from 3 to 19 (workspace 1's id). `switch 3` brought every pill back to its first state.
- `deskChanged` unchanged: the notification `dev.diegorv.koko-spaces.deskChanged` (`Sources/KokoPlatform/BarSnapshot/LiveDeskChangeNotifier.swift:8`) appears in `git log -S deskChanged -- Sources` only in ffe2c49 (Issue 03).

### 2. Raycast: removed

Removed by the owner on 2026-11-24 (commit f814208): Raycast asks for an account before it lets you add a script command. Not run.

### 4. Arrangement B, then lid closed: pass (14:44–14:46)

- Arrangement B, set with `displayplacer` (AW at (0,0), MacBook at (242,1080)): `koko state` lists both displays. AW2724HF `isMain: true`, frame (0,0,1920,1080), workspace 2; Built-in Retina Display frame (242,1080,1470,956), workspace 20. `koko switch 3 --display 1 --dry-run --json` → `"display":"48BEBDA8-…#0"` (the AW, main); `--display 2` → the MacBook.
- Lid closed (owner's hands, 14:45:22): `koko state` lists only the AW2724HF, `isMain: true`, at (0,0). `--display 1` → the AW. `--display 2` → exit 3, `{"code":"no_such_display","message":"No display 2","choices":["48BEBDA8-…#0"]}`.
- Lid opened, arrangement A set with `displayplacer` (MacBook at (0,0), AW at (-242,-1080)): `koko switch 3 --display 1 --dry-run --json` and `--display main` both → `"display":"37D8832A-…#0"` (the MacBook). So `1` follows the main display even when the AW sits above it.
- Note, not a failure: `koko --help` says the display is "1-n in reading order", which reads as if the AW (the top display in A) were 1. What the CLI does matches the gate ("`--display 1` follows the main display"); the help wording does not say that main comes first.

### 6. Trust: pass (14:46–14:47)

- Owner turned koko.spaces off in System Settings → Privacy & Security → Accessibility. `koko ping` → `"trust":"revoked"`, exit 0. `koko switch 2 --json` → exit 4, `{"code":"not_trusted","message":"koko does not have the Accessibility permission"}`.
- Owner turned it back on: `koko ping` → `"trust":"trusted"` within a second, same pid 54095, no relaunch.
- The "before the grant" case (a fresh install that never had the grant) was not run.
