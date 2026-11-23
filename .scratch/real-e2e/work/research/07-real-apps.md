# 07 - The owner's real apps, as found 2026-11-23 (read-only survey)

Method: `defaults read`/`plutil` on Info.plist, `sdef`, System Events read-only queries, `agent-desktop list-apps/list-windows/list-displays`, repo grep. Nothing was launched, activated, moved or sent. Window counts are System Events counts of real windows (agent-desktop also lists hidden 30-pt and 64-pt helper "windows", ignore them). Titles are not recorded.

## Displays right now

| id | role | frame (pt, top-left origin) | scale |
|---|---|---|---|
| 1 | main, MacBook Air (built-in) | 0,0  1470x956 | 2.0 |
| 2 | AW2724HF, external | -242,-1080  1920x1080 (above the MacBook, centred: its x range is -242..1678) | 1.0 |

Arrangement A of the repo: the external is above the main display. Visible frames are smaller (menu bar/Dock; the repo recorded y 30-967 on the AW, about 949 pt visible height on the MacBook).

## Table

| App | Bundle path | Bundle id | Version | Running now | Windows now | Tech | AppleScript | New window, programmatic | Single window | Quit/relaunch by a test |
|---|---|---|---|---|---|---|---|---|---|---|
| Herdr | /Applications/Herdr.app | dev.herdr.app (helper: dev.herdr.core, 2 procs) | 0.1.17 | YES | 1 (at -242,-996, 1002x996, on the AW) | native arm64 Mach-O, no Frameworks dir, not Electron/Tauri | none (no sdef) | do not | n/a | NEVER |
| kitty | /Applications/kitty.app | net.kovidgoyal.kitty | 0.49.2 | no | 0 | native (own GL renderer) | no (NSAppleScriptEnabled absent, no sdef) | `open -na kitty --args --title X`, or `kitty --single-instance --title X` | multi | yes, if the test launched it |
| Visual Studio Code | /Applications/Visual Studio Code.app | com.microsoft.VSCode (process name "Code") | 1.147.0 | YES | 0 real windows by System Events (only hidden helper entries) | Electron | none (no sdef) | `code -n <folder>` (if `code` CLI on PATH) or `open -na "Visual Studio Code" --args -n <folder>`; Cmd+Shift+N | multi | only a window the test opened, never the app |
| GitHub Desktop | /Applications/GitHub Desktop.app | com.github.GitHubClient | 3.6.5-beta1 | YES | 1 (760,-996, 960x996, on the AW) | Electron | none | none good; `github <path>` CLI opens a repo in the same window | effectively single | do not quit (owner's workspace 2 preset) |
| T3 Code (Beta) | /Applications/T3 Code (Beta).app | com.t3tools.t3code | 0.1.11 | YES | 1 (-242,-996, 1002x996, on the AW) | Electron | none | none known | single | NEVER (live work) |
| Claude (desktop) | /Applications/Claude.app | com.anthropic.claudefordesktop | 6.28899.6 | no | 0 | Electron | none | none known; Cmd+Shift+N opens a new chat in the same window | single | yes if the test launched it |
| WhatsApp | /Applications/WhatsApp.app | net.whatsapp.WhatsApp | 26.46.21 | YES | 1 (parked: 1677,-52, 1920x996, on no display, so its workspace is hidden) | native universal binary, has WAAppKitBridge (Catalyst-style port, not Electron) | none | none; reopening shows the same window | single | owner's chat session, avoid quitting |
| Google Chrome | /Applications/Google Chrome.app | com.google.Chrome | 158.0.8127.37 | YES | 0 now (running with no window) | Chromium, native shell | YES (sdef: `make new window`, `window`/`tab` classes, NSAppleScriptEnabled=1) | `open -na "Google Chrome" --args --new-window about:blank` (the repo's own recipe) or AppleScript `make new window`; Cmd+N | multi | closing the last window leaves it running; do not quit (may hold owner session); close only own windows |
| Finder | /System/Library/CoreServices/Finder.app | com.apple.finder | system | YES (always) | 0 now | native | YES (full Finder dictionary: `make new Finder window`, `set target of window`) | AppleScript `make new Finder window to POSIX file "/tmp/koko-e2e-x"`; `open /tmp/koko-e2e-x` | multi | cannot be quit; close only own windows |
| ChatGPT | /Applications/ChatGPT.app | com.openai.codex (note: id says Codex) | 26.1111.21308 | no | 0 | native arm64 with "Codex Framework" and Sparkle | no (NSAppleScriptEnabled=0) | none known; Cmd+N probably new chat | assume single | yes if the test launched it |
| KokoBrain | /Applications/KokoBrain.app | com.diegorv.kokobrain | 5.0.0 | no | 0 | native arm64 (executable `kokobrain`) | none (no sdef) | none known | assume single | yes if the test launched it |
| Todoist | /Applications/Todoist.app | com.todoist.mac.Todoist | 9.30.0 | no | 0 | Electron | none | none known (Cmd+N is quick add, a dialog) | single | yes if the test launched it |

Also running and relevant: iTerm2 (com.googlecode.iterm2, 1 real window "-zsh" at -242,-996 on the AW), koko.spaces itself (dev.diegorv.koko-spaces, background, pid 41673). Also installed but not in the list: TextEdit, Terminal (system), Spotify, Slack, Safari.

Installed state: all 12 are installed. Running now: Herdr, VS Code, GitHub Desktop, T3 Code, WhatsApp, Chrome, Finder (7). Not running: kitty, Claude, ChatGPT, KokoBrain, Todoist. The test therefore must launch five apps itself and must treat the seven running ones as owner state.

## What a test must never do

1. Herdr: never quit, close, activate, send keys, resize. It hosts the live Claude session. Moving it with koko is allowed by the repo's earlier smoke rules, but a read-only observer should not.
2. T3 Code (Beta): never quit or close (repo rule, Issue 20, plus live work).
3. VS Code: closing the last window or quitting can raise "save changes" or lose unsaved work. It currently shows no real window, but the process is live; do not quit.
4. GitHub Desktop: part of the owner's workspace 2 preset. Do not quit.
5. WhatsApp and Chrome: Chrome has the owner's session. WhatsApp is a live login. Do not quit either.
6. Repo rule (Issue 20 and 25): quit only apps the test launched, close only windows the test opened, record both for teardown. Nothing unrecorded.

## How to get throwaway windows

| Need | Recipe |
|---|---|
| Chrome window | `open -na "Google Chrome" --args --new-window "data:text/html,<title>koko-e2e-1</title>"` (distinct title, no network). Or `about:blank` (title is empty, as the repo's smoke does). Close it by its AX close button, or AppleScript `close (first window whose title contains "koko-e2e-1")`. `-n` on `open` starts a new instance only if the profile allows; for a running Chrome it hands the args to the existing process and makes a window. |
| Finder window | `mkdir /tmp/koko-e2e-x; osascript -e 'tell application "Finder" to make new Finder window to POSIX file "/tmp/koko-e2e-x"'`. Title is the folder name (distinct). Close with `close (first window whose name is "koko-e2e-x")`. |
| kitty window | `open -na kitty --args --title koko-e2e-k sh -c 'printf "\e]2;koko-e2e-k\a"; sleep 600'`. The repo's discovery rejected driving kitty because `open -na` starts a second process that only a pid kill can undo; if used, record the pid (`pgrep -n kitty`... only the one started) and kill that pid at teardown. kitty has no AppleScript. |
| Terminal / iTerm window | The repo's choice. Terminal: `tell application "Terminal" to do script "printf '\\e]0;koko-e2e-t\\a'"`. |
| TextEdit document | `open -na TextEdit`; or `tell application "TextEdit" to make new document`. TextEdit is scriptable, resizable, quits cleanly. This was the repo's original document role. |
| VS Code | `code -n /tmp/koko-e2e-x` makes an empty-folder window titled after the folder, no unsaved work. Close with its close button (empty folder, nothing to save). |
| Apps without extra windows (T3, Claude, WhatsApp, ChatGPT, Todoist, KokoBrain, GitHub Desktop) | Single-window: the test can launch (if not running), seat, move, and (if launched by the test) quit. Not extra windows. |

## Per-app notes and known quirks (from the repo)

Minimum sizes, from `.scratch/aeroespace-fork/hand-test.md`, `.scratch/zone-layout-editor/work/review-findings.json`, `.scratch/mvp-01-hardening/issues/05-parked-positions-on-this-mac.md`:
- GitHub Desktop: minimum width 960 pt (the only entry in the old fork's table). In a 735 pt half on the MacBook it spills 225 pt past the edge. Seen at 960x937 (park test) and 960x996 now. A 960 pt zone fits exactly on the AW2724HF half.
- KokoBrain: minimum width 800 pt (spilled from a 490 pt third).
- Claude: minimum width 600 pt (14 pt over in a 586 pt zone).
- WhatsApp: was seen at 800x874 (Issue 05); its current window is 1920x996 but parked off-display. Minimum not documented.
- Herdr: seen at 1184x937 (park test) and 1002x996 now. No minimum recorded.
- No source for VS Code, T3 Code, Chrome, kitty, ChatGPT, Todoist minimums. Discover them by trying to size a window small, only on a test-owned window.

Grab and drag quirks (Issue 25, daily-workflow-gaps 04 and 06):
- A maximized Chrome window cannot be grabbed by any of six fixed title-bar points (its tab strip is the title bar), and KokoBrain's own custom title bar was not grabbable either. The fix path is the zone hotkey (Issue 06, done: Chrome maximized at (0,87,1470,803) went to (0,87,735,803)) or picking the grab point from the title bar's AX element. A test for these two apps should use the hotkey, not a drag.
- Spotify (not in the list) has a custom title bar and a drag at its top edge +12 pt moved nothing.
- Electron apps (VS Code, GitHub Desktop, T3, Claude, Todoist) and kitty may report frames late or rounded: keep the frame tolerances and wait up to about 5 s. `koko state` listed a relaunched GitHub Desktop only after about 20 s (state.json lag).
- Chrome posts focus changes for its own window while in the background (Issue 21 probe), so a front-app assertion can flip. T3 Code did the same (Issue 22).
- Park positions: every app parks at the display corner (about (1919, 935) on the AW); apps move the point by up to about 50 pt (WhatsApp dy -51, Chrome dy about -9). That explains WhatsApp's x=1677 here: its workspace is hidden, not a bug.
- Owner windows can cover a whole display (T3 and Herdr covered the AW on 2026-11-22), so a "bare desktop point" may not exist. Right now Herdr, T3 and iTerm2 all sit at (-242,-996) on the AW, GitHub Desktop at (760,-996), so the AW is full.
- Apps opened in the background: `open -a` followed at once by a send finds no front window (spec gap in Issue 21).
- Closing the last window: Chrome, VS Code, GitHub Desktop and the Electron apps on macOS usually keep the process (red close does not quit); Finder never quits; kitty quits when its last OS window closes (default `macos_quit_when_last_window_closed no` keeps it running, so check the user's kitty.conf before trusting this). Not tested here, nothing was closed. Treat as expected, verify in the first test run.

Owner's real layout (hand-test.md, spec.md): workspace 1 Herdr beside a VS Code and GitHub Desktop stack; workspace 2 preset `h_tiles` GitHub Desktop 51.6% and Herdr 48.4%; workspace 3 KokoBrain and Claude side by side or stacked; workspace 4 Spotify (either display) and T3 alone. Real e2e scenarios should mirror those, using test-launched apps where possible.

## Scripting facts a test can use

- Only Chrome and Finder have usable AppleScript window creation. TextEdit and Terminal (system) also do. All Electron apps, kitty, Herdr, KokoBrain, WhatsApp and ChatGPT do not.
- For every other app: window creation = `open -a`/`open -na`, a CLI (`code`, `kitty`), or a keystroke (needs the app focused, so it steals focus and may land in Herdr: avoid).
- Reading is safe through System Events or `agent-desktop list-windows` (note process name quirks: VS Code is "Code", WhatsApp's name starts with an invisible U+200E).
- Bundle id oddities: ChatGPT is com.openai.codex, VS Code's process name is "Code", T3 Code's name contains "(Beta)".

## Not verified

Closing behaviour, real minimum sizes of the apps with no repo record, whether the `code` CLI is on PATH, and whether KokoBrain/ChatGPT/Todoist expose a new-window shortcut were not checked (not allowed to launch). Chrome and VS Code showing 0 windows may be due to the windows being on a hidden workspace parked off-display (System Events "windows" excludes none, so more likely truly windowless), re-check before relying on it.
