# R3: safety audit, test quality, ticket slicing

Reviewer R3. I read `brief.md`, D1–D7, research 04 and 05, `docs/agents/issue-tracker.md`, `docs/agents/triage-labels.md`, `.agent-relay-lite/config.json`, the two example Issues, and the cli-evolution spec (Tickets, Release gate). I ran nothing. "D1 §4" means section 4 of `D1-harness.md`. Severity: **S1** means it can destroy owner work or reach the live Claude session, **S2** means it can leave the owner's desk or state wrong in a way that needs repair, **S3** means a nuisance or privacy cost, **S4** means cosmetic.

## Verdict in short

- D1's safety skeleton is sound: entries are written before use, replay order is fixed, the `kh` guard checks at post time, preflight only reads, and the CLI is refused while no backup exists. Most of the holes below are cases where D2–D7 step outside D1, or where the design docs contradict each other.
- The four S1 holes: (1) text and Return typed into a koko prompt can spill into Herdr; (2) `e2e:restore` can overwrite a newer owner state and deletes what it replaces; (3) quit policies let the suite quit owner apps that hold live work (kitty, Claude/Codex, KokoBrain, TextEdit); (4) quitting Chrome overwrites the owner's "last session".
- The biggest test-quality flaw: expected zone rects are computed from koko's own `visibleFrame` and zone fractions (D2–D6). That mirrors koko's math, so a whole class of bugs passes, including the MVP03-24 bar-inset bug that D3-01 claims to catch.
- The second: many checkpoints accept "whichever branch macOS took". Run to run, the report then covers different code without saying so. A small throwaway window app (aerospace pattern 7), used for path-specific checks, fixes most of these cases.
- The full design does not fit the brief. D2–D7 add up to about 90–95 min plus `fresh()` cycles, against the 30–60 min the brief allows. The Dev desk is built five times (D2-02, D3-04, D4-01, D5-01, D7 day01). Slicing must dedupe.
- Slicing: 23 Issues: three harness Issues that touch no desk (01–03), two driver Issues (04 `kh`, 05 apps), a supervised probe run (06), then the Dev desk as the first vertical slice (07), then the families in pairs, gated by a `ready-for-human` live-run Issue. The smoke deletion is blocked by cli-evolution Issue 10, which adds `scripts/smoke/cli.py`, and by its Release gate item 9, which runs the smoke.

---

## 1. Safety audit, ranked

Every hazard the lens names, with an answer to "is D1's mitigation enough?". Details follow the table.

| Hazard | Sev | D1 enough? | Missing (section) |
|---|---|---|---|
| Typed text or Return reaching Herdr when a prompt closes mid-word | S1 | no | pid-posted text, AX-pressed buttons, no Return (S1-1) |
| A hotkey with Herdr in front (D2-02), activating Herdr (`open -a Herdr`) | S1 | no | drop `--allow-protected` for keys; guard `open`/`activate` (S1-1) |
| Synthesized ⌘Tab landing on Herdr (D7) | S1 | partly (refused today, D7 relies on it) | `activate` stand-in only (S1-1) |
| A window-target hotkey koko does not hold, after a relaunch | S2 | no (canary only on global presses) | "hotkeys armed" gate (S1-1) |
| Stuck ⌃⌥⌘/⇧ or mouse button after `kh` is killed | S2 | no | SIGTERM first, `kh release-all` (S1-1) |
| Typing at the lock screen or screensaver | S2 | no (checked at preflight only) | lock check before every post (S1-1) |
| Quitting or closing Herdr or T3 Code | S1 | yes (guard, `never`) | also refuse `pkill`/`killall`, `kh close` of unregistered ids (S2-9) |
| Quitting an app with unsaved or live work (kitty shells, Codex tasks, KokoBrain) | S1 | no (`if-clean` trusts AX marks Electron lacks) | launched-only, lstart rule (S1-3) |
| TextEdit `close every document saving no` | S1 | no | close by name only (S1-3) |
| Chrome "last session" overwritten by a test-only quit | S1 | no | Chrome `never`, throwaway for S-AC-08 (S1-4) |
| Relaunched owner apps lose their workspace in the restored desk | S2 | not mentioned | v1 quits suite-launched apps only (S1-3) |
| `e2e:restore` days later overwriting newer owner work | S1 | no | move aside, age and diff, `--yes` (S1-2) |
| Restore across a koko build change (schema bump, `.bad`) | S1 | no | build check in the manifest (S1-2) |
| Crash in the middle of a restore | S3 | yes (per-file rename, `pending/` kept) | idempotence test; `pending.tmp` (S1-2) |
| koko relaunched by something while files are swapped | S2 | partly (waits for the pid to exit) | re-check the pid around each rename (S1-2) |
| A pending backup from an older run | S2 | yes (preflight refuses) | runId check before `fresh()` deletes anything (S2-9) |
| `snapshot.json`, `UserDefaults` not backed up (D2-01 deletes `snapshot.json`) | S2 | no | whole folder plus defaults (S1-2) |
| Two runs at once, or a relay build running the live suite | S2 | no | run lock, `E2E_LIVE=1` (S1-2) |
| Owner windows left moved or parked; baseline taken after koko's unpark | S2 | no (Q2 open) | two baselines, put back while koko is quit (S2-5) |
| Windows off-screen when koko is down at teardown | S2 | partly (R6 reports only) | input-free AX rescue (S2-5) |
| Gather pulling the owner's Chrome into test zones (D5) | S2 | no | `noOwnerWindowsOf` (S2-5) |
| The owner returns during a drag | S2 | partly (500 ms poll; the call finishes) | abort inside `kh` between events (S2-6) |
| Replay quitting apps the owner is now using | S3 | no | leave suite apps running on owner abort (S2-6) |
| Arrangement left in B | S2 | partly (D4-10 has its own restore) | `arrangement` restore entry; opt-in first (S2-7) |
| macOS settings changed (DND in D4, AX flags in D3) | S3 | yes for tiling and wallpaper | DND read-only; record `AXManualAccessibility` (S2-8) |
| Automation prompt hanging an AFK run | S3 | no | preflight Apple Event per target (S2-8) |
| `rm`/`kill` with a computed or matched target (D6's `pgrep -f`) | S2 | partly | `safety/fs.ts` allowlist; koko kill rule (S2-9) |
| WhatsApp or Claude logins | S4 | n/a | quitting does not log out; updates-on-quit are the real risk (S1-3) |
| Screenshots of chats and tabs | S3 | no | crop, keep outside the repo (S3-10) |

### S1-1. Keys reaching Herdr (the live Claude session)
D1 today: `kh key` refuses when the front app is protected, `--expect-window`/`--expect-koko` re-check focus inside `kh` right before `CGEventPost`, and a global press first focuses a suite "keyboard sink". The holes:
- **Typing a word into a koko prompt (D2-02 step 2, D2-05 step 2, D7 day01/02/03/04).** `kh` has no `type` verb, and each letter is a separate post. If the prompt closes after the first letter (focus stolen by a launching app, a notification, the prompt's own close-on-resign), the remaining letters and the **Return** go to whatever is front next. On a switch to Dev, that is Herdr. A Return into Herdr submits whatever is in the Claude prompt. Fix: never post text through the HID tap. Use `CGEventPostToPid(kokoPid, …)` with `CGEventKeyboardSetUnicodeString`, so each event is delivered to koko's process only and cannot reach another app even if focus moves. Re-check, per character, that koko's prompt window is the key window, and stop on the first mismatch. Never type Return: press the default button by AX (D5 already sets the value by AX and presses "Add"/"Save"). D2's reason for typing ("only typing proves the selection replaces the pre-fill") is covered by reading `AXSelectedTextRange` = the whole string (D2 02.b does this) plus one pid-posted letter.
- **`--allow-protected` on `kh key`.** D2-02 step 4 presses ⌃⌥⌘F1 with Herdr in front, and step 3 activates Herdr with `open -a Herdr`. Remove `--allow-protected` from `key` entirely (keep it for `drag` only), place Herdr only with `koko zone/send --window`, and add a `core/guard.ts` rule: no `open -a/-b`, `activate` or `kh focus` that targets a protected bundle. D4-07 already says "never activate Herdr".
- **Synthesized ⌘Tab (D7 day01 step 10, day02, day03, day04).** D2/D4 say macOS ignores it; D7 depends on it, and `kh --global` refuses non-⌃⌥⌘ combos anyway. Use `NSRunningApplication.activate` (D4) everywhere, label it "⌘Tab stand-in", and delete the ⌘Tab key path. With a wrong Tab count, a real ⌘Tab can also land on Herdr.
- **Window-target presses when koko does not hold the hotkey.** D1's events-log canary runs only after `{global}` presses. A `{window}` press (⌃⌥⌘F2 on GitHub Desktop, WhatsApp, Claude) goes to that app if koko lost the hotkey: after `fresh()` relaunches, after S-AC-10/11, S-PRE-11, S-day-05, or when Rectangle steals ⌃⌥⌘→. Fix: a "hotkeys armed" gate after every koko launch. Check the menu for no "Hotkeys Unavailable" row, then press a no-op hotkey (⌃⌥⌘ + the digit of the workspace the focused display already shows, a re-assert) with the sink in front, and wait for its `hotkey` line. No window-target press is allowed until that passes.
- **⌘-keys to apps (D6: ⌘N, ⌘W, ⌘M, ⌘H).** Replace ⌘W with `kh close` and ⌘M with `kh minimize` (D6 already has the fallback). Keep ⌘N/⌘H only through `CGEventPostToPid` plus `--expect-window`, as D6 proposes.
- **Stuck modifiers or mouse button.** `proc.ts` times out and kills `kh`. A SIGKILL mid-chord or mid-drag leaves ⌃⌥⌘/⇧ or the left button logically down. The owner's next key then reaches Herdr with modifiers, and koko keeps a drag open, which defers re-asserts until button-up. D3 §Gestures item 9 has an atexit release, but SIGKILL skips atexit. Fix: `proc.ts` sends SIGTERM first and waits 1 s. After any `kh` input call that did not exit 0, run `kh release-all` (key-up ⌃⌥⌘⇧, mouse-up at the current point). Teardown always ends with `kh release-all`. A self-test checks that `kh.ts` does this.
- **Screen locked mid-run.** `caffeinate -d -i` may not stop the screensaver or password lock if synthetic events do not reset the idle timer (R2 is unverified). Typing at the lock screen means failed password attempts. Fix: `kh` checks `CGSessionCopyCurrentDictionary` (on console, not locked) before **every** post, not only at preflight, and refuses with exit 3. The harness then aborts as for owner input.

### S1-2. Restore destroying newer owner state
D1 today: `pending/` blocks the next preflight; restore quits koko, writes tmp files, renames them over the live ones and checks the sha. The holes:
- **A stale pending restored days later.** After a crash, koko keeps running on the test state, and the owner may rebuild their desk on it before running `e2e:restore`, which then silently replaces that work. Fix: restore **moves the live files aside** into `done/<runId>/displaced/` before renaming, and never deletes. `e2e:restore` prints the backup's age and a one-line diff (workspaces and names, counts), and asks for `--yes` when stdin is a TTY. The teardown path passes `--yes` itself.
- **The installed app changed between backup and restore** (the owner, or an e2e Issue, ran `install.sh` mid-run; research 04 suggests reusing it as a step). A build with a newer `state.json` schema sets the restored file aside as `.bad` and first-launches, and the owner's workspaces are gone (DWG Issue 04: "a schema 5 file is set aside"). Fix: the manifest records the app's version, build and binary sha. Restore refuses on a mismatch and tells the owner to reinstall the backed-up build or accept. Nothing in a run may call `install.sh`.
- **Not everything is backed up.** D2-01 deletes `snapshot.json` (the bar's input, `bar-bridge.md`), which D1 does not back up. koko's `UserDefaults` domain (the old `barTopInset` key read by D2's variation, the login item, settings-window state) is not backed up either. D7's proposed S-set "Restore defaults" and hotkey-recorder scenario may write there. Fix: back up the whole `dev.diegorv.koko-spaces/` folder except `socket/`, plus `defaults export dev.diegorv.koko-spaces -`. Restore re-imports the defaults while koko is quit. `fresh()` deletes only via `safety/fs.ts` (below).
- **Something relaunches koko between quit and rename** (sketchybar or Raycast calling `open koko://…`, a login item). koko would then rewrite `state.json` over the restored file. Fix: check that koko's pid is absent immediately before each rename and again after the sha check. If koko came back, quit it and redo. Compare the sha **before** relaunching (D1 does), and relaunch koko only if it was running at the start.
- **Concurrent or unintended runs.** A relay-lite build in a worktree could "verify" by running `bun run e2e` while the owner's Herdr session runs it, or while the owner works. Fix: a run lock (`koko-spaces-e2e/run.lock`, O_EXCL, with pid + lstart); `bun run e2e` refuses unless `E2E_LIVE=1` is set; and every e2e Issue's Notes say "never run `bun run e2e` in the relay". The HID-idle preflight does not protect here: a relay agent is itself AFK.
- `pending.tmp/` left by a crash in backup step 3 is not handled. Preflight should name it and `e2e:restore` should remove it (the live files are still intact at that point).

### S1-3. Quitting owner apps that hold live work
D1 today: `kh unsaved` (AX edited, sheet, dialog), quit policies, no force-kill. The holes:
- **D1's catalog and D6 disagree.** D1 gives Claude, ChatGPT (`com.openai.codex`, which runs agent tasks), KokoBrain (the owner's notes app, save model unknown) and kitty the policy `if-clean`. D6 says launched-only. Electron apps expose no edited mark (R3), so `if-clean` means "quit". **kitty `if-clean` would quit the owner's terminal and every shell and job in it.** Fix: `launched-only` for claude, chatgpt, kokobrain, todoist, kitty; `never` for herdr, t3, finder, iTerm2. "Launched by the suite" requires the pid's `lstart` to be later than the run start. `open -na kitty` could otherwise hand back the owner's pid, and D3/D6's `kill <recorded pid>` would then kill the owner's kitty.
- **TextEdit control (S-AC-06): `close every document saving no`.** If TextEdit restores the owner's documents at launch (Resume), this discards a never-saved one. Close only the documents the suite created, by name.
- **Every owner app the suite quits and relaunches loses its membership in the restored desk.** Fingerprint re-match is not built (brief), so the relaunched window is a new key. After the restore, the owner's WhatsApp or GitHub Desktop joins whatever workspace is shown where it opens, not the owner's "Chat". This follows directly from owner decision 2 and is not in any design doc. Recommend: v1 quits only suite-launched apps. Scenarios that need "an app quits and reopens" use Claude, ChatGPT, Todoist or KokoBrain when they were not running at the start (research 07 found none of them running), or the throwaway app. GitHub Desktop and WhatsApp quits (S-AC-03, S-AC-06, S-PRE-10) become opt-in.
- Quitting an app with a downloaded update (Sparkle install-on-quit, Electron) installs it mid-run: the version changes and a "What's new" window joins as a managed window. Record app versions at preflight and after each relaunch, and report any change.

### S1-4. Chrome session loss
Chrome writes its "last session" when it quits. If the suite quits Chrome with only test windows (S-AC-03, S-AC-08, with `if-no-windows` satisfied because the owner had 0 windows), the owner's restorable session becomes `data:` pages. `--restore-last-session` (D6) can also bring back the owner's real session into a test run. Test windows opened with `--new-window` or ⌘N go into the owner's profile history and Chrome Sync's open-tabs list. Fix: Chrome is **never quit** in v1 (policy `never`); S-AC-03/S-AC-08's Chrome parts move to the throwaway app (which can reopen at a saved frame, the exact S-AC-08 trigger). Optionally open test windows as `--guest` (no history, no sync). Check on the probe run that a guest window keeps the bundle id and AppleScript titles.

### S2-5. Owner windows left moved, parked or off-screen
- **The baseline is taken at the wrong moment.** D1 §4 step 3 records the owner-window baseline after koko quit, when koko has unparked every window, so the owner's hidden windows appear on screen in the baseline. Take two baselines: before the quit (frames plus which are parked: the owner's real desk) and after it.
- **Q2, put windows back.** Yes, and in this order: restore the files, then, **while koko is still quit**, AX-set every surviving owner window (same CG id, pid and lstart) to its pre-quit frame (parked ones to their corner), then relaunch koko. koko then re-observes a desk that matches its restored state. After relaunch, verify that every owner window is at its pre-run frame ±2. The leftovers report lists failures.
- **koko down or stuck at teardown** (R6, a failed relaunch after S-AC-11's `kill -9`, a crash loop). Windows stay parked off-screen, and nothing unparks them. Add an input-free "desk rescue" replay step: if koko is not running at the end, AX-move every window that lies on no display to its pre-run frame (or centre it on the main display). Then report.
- **Gather and seats can pull owner windows into test zones.** D5's gather takes the lowest key of the app from any hidden workspace. When the owner's Chrome or VS Code windows are parked in a hidden workspace (they will be, as soon as a family adds a workspace on their display), `⌃⌥⌘L` gathers the owner's window. D5's preflight guard ("no foreign Chrome parked") then trips mid-family on a normal desk, so the family SKIPs. Fix: a scenario that seats or gathers bundle B declares `needs.noOwnerWindowsOf: [B]`, or uses the throwaway app's bundle.

### S2-6. The owner returns mid-run
- Detection: a poll every 500 ms, and an in-flight `kh` call "finishes". A 40-step drag runs 1–2 s against the owner's hand. Move the check into `kh`: before each event of a sequence, read `CGEventSourceSecondsSinceLastEventType(.hidSystemState, …)`. On real input, release everything and exit 3. Probe R2 decides whether this works with the `.hidSystemState` source D3 needs for ⇧. If synthetic events reset the counter, post from a private source and confirm koko still sees ⇧.
- Replay with the owner present quits suite-launched apps the owner may already be typing in. On an owner abort: close owned windows and restore the state, but leave suite-launched apps running and list them.
- An owner STOP path that needs no keyboard: the run stops at the next step boundary if `koko-spaces-e2e/STOP` exists. Herdr's Claude session can `touch` it.

### S2-7. Display arrangement (D4-10)
D4's guards are good: the flip is built from the saved `displayplacer` line with origins changed only; a `finally` restores it; CG bounds are polled; `e2e:restore` runs the line first. Gaps: D1's `Entry` union has no `arrangement` kind (add `{kind:"arrangement"; line; expectFrames}`, written before the first flip); `displayplacer` ids must be the persistent ones; a flip can leave owner windows moved by macOS (covered by the S2-5 put-back). D4 makes D4-10 AFK by default. I would keep it opt-in (`E2E_DISPLAYS=1`) until one supervised run has crashed the harness on purpose between flip and restore and `e2e:restore` brought arrangement A back.

### S2-8. macOS settings
D1 refuses and never writes (good; Q3: keep refusing). D4 wants "Do Not Disturb on for the run". That must be a read-only preflight warning, never a write: a crash would leave Focus on, and the owner would miss notifications. D3 sets `AXManualAccessibility=true` on VS Code and GitHub Desktop. It is a write to owner apps that lasts until they quit, so record it in the report. Automation (TCC) prompts for osascript to Chrome, Finder and System Events would hang an AFK run. Preflight should run one harmless Apple Event per target and refuse on -1743, as `kk.py:285-304` does.

### S2-9. Guard holes in `core/guard.ts`
Classify the `kh` argv too: `close`/`minimize` only for registered CG ids; `set-frame` only for owned windows or the scenario's `mayMove` owner windows (D2-01 AX-places Herdr and GitHub Desktop); `focus` never on protected bundles. Refuse `pkill`, `killall` and `kill` of any pid not proven. Add a koko rule: `kill -9` only for the pid `koko ping` reports, after checking that its executable path is inside `~/Applications/koko.spaces.app` and its lstart is unchanged. Replace D6's `kill -9 $(pgrep -f …)`. Use `osascript` with `tell application id "<bundle>"` only, never by name. All deletes go through `safety/fs.ts`, with an allowlist of absolute paths: koko's folder files while `pending/` holds this run's manifest, `/tmp/koko-e2e-*`, `koko-spaces-e2e/` and `e2e/out/`. Never `rm -r` on a computed path. Pruning `done/` never touches `pending/`.

### S3-10. Privacy
Screenshots of whole displays capture WhatsApp chats, the owner's tabs and the Herdr session. Keep them in Application Support (Q7: not `e2e/out`, which is deleted with a worktree and is one `git add -f` from a commit). Crop to the display region under test, and never attach them to Issues or Artifacts. Granting Accessibility and Screen Recording to the process tree means granting them to Herdr, and so to the Claude session in it (D3 Open question 2). That is the owner's call, and it belongs in the setup doc.

### S4
`code -n /tmp/koko-e2e-*` fills VS Code's recent list and can show a workspace-trust dialog. `open -a Finder` (reopen event) creates a new owner Finder window when none is visible. Typing by key code assumes a Latin layout; use unicode-string events.

---

## 2. Test quality

### 2.1 Oracles that mirror koko (fix first)
D2 ("koko's visible frame already has `barTopInset` cut"), D3 (`R(z,v)` from `koko state`), D4 ("read live from koko state"), D5 and D6 (`zoneFrame` "taken from ks") all compute expected rects from **koko's own** `visibleFrame` and zone fractions. If koko resolves a zone in the wrong display's frame, ignores the inset, or stores wrong fractions after a template choice, the window lands at koko's wrong rect and the check passes. D1's `frames.zoneRect` is the right shape: it starts from `kh displays` (NSScreen visible frame) and the harness's pinned `barTopInset`. Rules for every family:
- Expected display geometry comes from `kh displays` and the pinned inset. A once-per-family checkpoint `display-geometry` compares that with `koko state.displays[].visibleFrame` and with the owner-desk sanity table (a third witness; a mismatch with the table is CHECK "desk changed"). R5 decides one line, not the source.
- Expected fractions of built-in templates come from a harness constant table. Divider results come from the drop point and the spec's magnet constants (D3 already does this). Fractions read from `koko state` are used only to check that koko's belief agrees with the frame.
- The parked-corner rule is never re-derived (D1 is right). Assert "overlaps no other display, ≤ 2 pt on its own", which is independent.

### 2.2 "Nothing happened" without a positive control
"Revision unchanged and frames unchanged" passes when the key never reached koko. D1 has the positive control (the events-log line); make it structural. `t.expect.unchanged(…)` requires a `handledBy` events-line pattern, and the scenario lint rejects one without it. Cases: D2 01.i (has it), D3 03.b/07.c/04.e, D4-02 step 5, D5 P02.c/P10.d, D6 AC09.c2. P10.d ("a rule never moves a tracked window") asserts membership only: add "frame unchanged". D6 AC12.c2 ("stay where they are"): add frames. D6 AC11.c2 says "effects ≤ out-of-place windows (expected 0)": make it `= 0`, since the desk was consistent at the kill.

### 2.3 "As built" checkpoints that freeze behaviour the owner may call a bug
D6 (AC03.c3, AC04.c2, AC07.c5, AC10.c3, AC12.c5), D5 P02.f, D4-07 after 3. Green PASS lines hide that the owner would see these as failures. Fix: a checkpoint flag `asBuilt: "<spec file>#<heading>"`. The report puts these in a "Behaviour you might not expect" section. If no spec sentence documents the behaviour, it is not as-built: it is CHECK "spec silent: owner decision needed" (D4-04 step 1, the half-way drag, is one of these). D5 P03.c is fine (the spec documents the trap).

### 2.4 Outcomes that depend on where macOS opens a window
Branches where either outcome passes: D3 05.c (seat vs Issue 18 path), D7 day01.c17, day02 step 6, day04.c9, day05.c11, D2-06/07, D4-03. Branches marked "not exercised": D5 P05.c/P06.e, D6 AC05.c3, AC08. Each run silently covers a different path, and an Issue 18 regression hides behind the other branch forever. Fixes, in order of preference:
1. **Throwaway window app** `KokoE2EWindow` (AppKit, about 100 lines, aerospace pattern 7, merged with D3's `KokoE2ESizer`): `--title`, `--frame x,y,w,h` (opens exactly there, on any display, over the bar, or at a park point), `--min w,h`, `--self-resize +N`, `--restorable` (saves its frame and reopens there). Use it for every *path* checkpoint: a window that opens on the other display (Issue 18), rescue at a park point (S-AC-08), opening over the bar (D7 day01.c8/c10 today pass trivially when Claude opens lower), self-sizing (DWG-16), and a launch panel (Issue 08). Real apps stay for the owner's story scenarios. This sits within the brief's "don't assume, real scenarios" rule: it pins the trigger, and koko under test is real. Owner decision, flagged in §4.
2. For real apps: set the saved frame before quitting (AX-move the window to display Y, then quit). D5 P06 already does this.
3. Where a branch is unavoidable, record it in `report.json`, and have `--history` show "Issue 18 path exercised in 0 of the last 5 runs" as a CHECK.

### 2.5 Hidden coupling between chained scenarios
- **No CLI rebuild exists for accordion marks**, so D2-03..07, D3-05, D5-02..08 and D4 cannot `build()` their start without the panel. Every `fresh()` should write seeded user templates (`e2e Halves 2↕`, `e2e Full ↔`, `e2e Priority 1↔`; D3/D4/D7 each invent one) so that every rebuild is `koko template`. One table in `dsl/fixtures.ts`, not per family.
- **`holds()` must compare a desk fingerprint** captured at the predecessor's end (memberSnap, zone fractions, marks, seats, variants, templates, shown map), not a loose predicate. Otherwise a half-broken desk is carried forward and later checks fail with misleading messages. D5 has no `build` for 02–08, 10 or 11. D2 has none for 03–07. D1's rule "every carried start must have a build" is not met yet.
- **Seats leak.** F-n snaps record seats that catch later windows of the same app (D3's Chrome seats in "Claude" and "Term" outlive c1/c2). Each scenario's `leaves` must list the seats it leaves, and `holds()` checks them.
- **Roles named mid-chain** (D5 `ChatChrome`/`WebChrome` from P04.g, D6's rule Claude→3 kept for S-AC-12, D2-06 relying on S-D2-05 freeing number 4). These must be stored in the fixture, not read from a previous scenario's variables.
- **Window keys are re-minted at every `fresh()`.** The registry join must be refreshed after each koko restart.
- D7 §5 says "a failing checkpoint stops its flow"; D1 §5 says only `gate: true` stops. Keep D1's rule.

### 2.6 Tolerances and flaky-by-design steps
The ±2/±4 pt and divider ±0.003 tolerances are tight enough, and D3's "INCONCLUSIVE when the drop missed its plan" is right. Watch: D7 day03.c1, the 100 ms activation race (D4 says 1 in 20 at 0 ms). It will be red now and then, and the owner will stop trusting the report. Either sequence it on the activation's events line (then it is no longer a race test), or move it into its own `race` tag with N repeats reported as a rate and kept out of the PASS/FAIL verdict. Screenshot-only facts (D5 P07.b's tile, D2 HUD text when AX cannot read it) are INFO, never PASS.

### 2.7 Contradictions to settle before any scenario is written (all decided by the probe Issue)
visibleFrame with or without the inset (D1 R5 vs D2/D3); the HUD text read by AX (D3) vs private, screenshot only (D2/D7); a `koko focus` requirement (D3) vs a `kh focus` fallback (D1); D3's own helper verbs (`grab-point`, `drag-move`, `drag-edge` with verify-follow and dropped-edge) vs D1's `kh` (merge D3's features into `kh`); typing (D2/D7) vs AX-set (D5); the status item per display (D2 OQ3); `open -a` = Dock click (D2 OQ4, D6).

### 2.8 Budget and dedupe
D2 ≈ 8 min, D3 ≈ 12.5, D4 ≈ 15, D5 ≈ 11+, D6 ≈ 12, D7 ≈ 31, plus preflight, restore and a `fresh()` per family: about 95 min. D7's run plan assumes 17 min for D2–D6. Cuts that lose little: build the Dev desk once (D7 day01 or D2-02 owns it; the others start from its fixture); drop D2-08 and the optional variations by default; D4-01 and D6's fixture become CLI-only `build()`s (no checkpoints beyond `holds()`). Then a `day` profile (≈ 35 min) and a `deep` profile (≈ 45 min), as D7 suggests.

---

## 3. Ticket slicing

### Principles
- Files: `.scratch/real-e2e/spec.md` (written from brief + D1–D7 + reviews) and `.scratch/real-e2e/issues/NN-<slug>.md`, in the example format: `**What to build:**`, `**Files:**`, `**File notes:**`, `**Blocked by:**`, `**Status:**`, `**Notes:**`, `**Test first:**`, a checkbox list, `## Comments`. Each Issue cites the real-e2e spec sections it needs (the relay agent reads only the Issue and the `config.json` docs).
- **Verification splits in two.** A relay build is AFK in a worktree and can run only `cd e2e && bun test && bun run typecheck`, `bun run e2e:build` (swiftc for `kh`; relay's `swift build` never compiles `e2e/native`), `kh selftest`, and `bun run e2e --list`. It must never run the live suite. The cli-evolution spec's rule applies: "Issues carry no manual-check boxes, because the relay agent cannot tick them". So live verification lives in separate `ready-for-human` **live-run Issues**: the owner installs main, leaves the Mac, and the Herdr session runs the named scenarios and pastes the report path into Comments. Each failure becomes a `needs-triage` Issue.
- **WIP limit through blockers.** Families written blind will be miscalibrated (aerospace 11-17: 97 failures, 7 harness bugs, 9 drift). So family Issues of wave N+1 are `Blocked by` the live-run Issue of wave N. relay-lite picks unblocked Issues itself, so the blocker is the only lever.
- Q4: add `cd e2e && bun test && bun run typecheck` to the e2e Issues' criteria only, not to `checks.suite`. The Swift Issues should not depend on Bun.

### Proposed Issues at a glance

| # | Title | Status | Real-e2e blockers | cli-evolution blockers (soft) | Size |
|---|---|---|---|---|---|
| 01 | The e2e harness runs an empty scenario and writes its report | ready-for-agent | none | none | L |
| 02 | Backup, restore and preflight protect the owner's state | ready-for-agent | 01 | 01, 03 | L |
| 03 | The koko driver and the independent oracles | ready-for-agent | 01 | 03, 04 | M |
| 04 | `kh`, the Swift hands | ready-for-agent | 01 | none | L |
| 05 | Apps, agent-desktop and the throwaway window | ready-for-agent | 01, 03, 04 | 09 (14) | M |
| 06 | Probe run on the owner's Mac (live run 1) | ready-for-human | 02, 05 | 01, 03, 04, 07, 09 | M |
| 07 | The owner's Dev desk from day zero | ready-for-agent | 06 | 03, 04, 07, 08, 09 (06) | M |
| 08 | Live run 2 | ready-for-human | 07 | n/a | S |
| 09 | Zones by hand: drags, dividers, ⇧ | ready-for-agent | 08 | 06, 07, 08, 09, 14 | L |
| 10 | Accordions, fitting and free frames | ready-for-agent | 08 | 06, 07, 08, 09, 14 (12) | L |
| 11 | Two displays without changing the arrangement | ready-for-agent | 08 | 04, 06, 07, 08, 09 (11) | L |
| 12 | A display change and the first switch after it | ready-for-agent | 11, 02 | 04 | M |
| 13 | Variants and seats | ready-for-agent | 08 | 07, 08, 09, 12, 13, 14 | L |
| 14 | Templates, rules and the next-morning relaunch | ready-for-agent | 13 | 08, 11, 12 | M |
| 15 | Apps come and go | ready-for-agent | 08 | 06, 07, 08, 09, 13 (11) | L |
| 16 | koko quits, crashes and relaunches | ready-for-agent | 08 | 06, 07, 08, 12 | M |
| 17 | A day in the life, flows 1–3 | ready-for-agent | 09–16 | 01–09 | L |
| 18 | A day in the life, flows 4–5 | ready-for-agent | 17 | 01–09 | L |
| 19 | Run profiles and the Issue's `E2E:` line | ready-for-agent | 07 | none | S |
| 20 | Live run 3, the full suite | ready-for-human | 09–19 | n/a | S |
| 21 | Delete the old smoke | ready-for-agent | 20 | 10 + Release gate | S–M |
| 22 | A home for the manual checks | ready-for-human, then agent | 02 | none | S |
| 23 | (optional) Settings and menu gaps, D7 S-set | ready-for-agent | 20 | 06 | S |

### Each Issue

**01 The e2e harness runs an empty scenario and writes its report** (L)
- Delivers: the `e2e/` Bun project and `.gitignore` lines; `core/proc|guard|clock|poll`; `dsl/scenario` (steps, checks, gates, the `after`/`fresh` shapes, filters, `--list`); `report/{model,markdown,json}` with the as-built section and the INFO status; the scenario lint (as-built needs a spec ref, `unchanged` needs `handledBy`); the static tests no-spawn, no-sleep and scenario-lint. One `S-harness-00` scenario touches nothing and proves the report.
- Verify: entirely in the relay (`bun test`, typecheck, `--list`). No live part.
- Note: the guard's koko rules follow the spec's Contract text, so no cli-evolution blocker. Keep the guard to argv classification to fit one build.

**02 Backup, restore and preflight protect the owner's state** (L, the heart of safety)
- Delivers: `safety/backup|restore|preflight|owner|signals|fs`; `restore-cli` with `--dry-run`; moving the live files aside (§S1-2); the age-and-diff prompt; the app-build check; the run lock, `E2E_LIVE`, the STOP file, `pending.tmp` handling; the whole-folder and defaults backup; the two baselines and the owner-window put-back (§S2-5). Scenario `S-harness-01`: backup → fresh koko → restore, with no desk input.
- Verify (relay): a temp-dir fs and canned `kh session`, `defaults` and `ps` outputs. Crash points are tested by killing a child run between each step and checking that `e2e:restore` converges.
- Verify (live, in 06): S-harness-01 supervised once, plus a deliberate SIGKILL between backup and fresh, then `e2e:restore`, then `cmp` on the files.
- Size: borderline. Split it at 02a (backup, restore, restore-cli, fs) and 02b (preflight, owner, signals, lock) if the relay's first attempt runs long.

**03 The koko driver and the independent oracles** (M)
- Delivers: `drivers/koko.ts` (exit codes, if-rev retry, `--help` capability probe, ping polling); `oracles/state` (schema 6), `join`, `frames` (independent geometry, §2.1), `events` (parser, `waitFor`, slices), and the `desk` invariants.
- Verify (relay): fixtures copied from cli-evolution Issue 03's exact-JSON test and from the events-log formats in `docs/spec/persistence-and-recovery.md`. It is blocked on cli-evolution 03/04 so that the fixtures are real output and not spec prose.

**04 `kh`, the Swift hands** (L)
- Delivers: `kh` with `keys` (pid-posted text, no Return), `mouse` (verify-follow and dropped-edge from D3), `windows`, `guard` (no `--allow-protected` for keys), `session` with the lock check before every post, `release-all` and `selftest`; plus `drivers/kh.ts` with the "hotkeys armed" gate, SIGTERM-then-release on timeout, and the ports of `probe.swift`, `ax.swift`, `drag.swift` and `pointer.swift`.
- Verify (relay): `bun run e2e:build` (relay's `swift build` never compiles `e2e/native`), `kh selftest` (pure tables: combo parser, protected bundles, `--global` needs ⌃⌥⌘), and fake-`Run` tests of `kh.ts`. It posts no events in the relay.

**05 Apps, agent-desktop and the throwaway window** (M)
- Delivers: `drivers/apps.ts` and `app-catalog.ts` (launched-only policies, the lstart rule, `NSRunningApplication.activate` as the ⌘Tab stand-in, Chrome `never`); `drivers/desktop.ts` (agent-desktop, headless only); and `KokoE2EWindow` if the owner agrees (§4 item 2).
- Verify (relay): fake-`Run` tests (0, 1 or 2 new-window candidates, quit decisions, the relaunch entry written before any quit) and a `swiftc` build of the throwaway.

**06 Probe run on the owner's Mac (live run 1)** (`ready-for-human`, M)
- Delivers: `bun run e2e:probe` (the agent can write it as a ready-for-agent sub-part) runs read-mostly probes in a supervised, hands-off session. It writes `e2e/probed.md` and the catalog values.
- Questions: R1 Carbon from flags-only events; R2 HIDIdleTime under synthetic vs private sources, with ⇧ still seen by koko; R3 the edited/sheet attributes per app; R4 the build panel's AX tree (tiles, ↕/↔ segments, variant buttons, AXShowMenu on tiles, prompts, alerts); R5 the inset; HUD text by AX; the status item per display; grab points per app (Herdr, GitHub Desktop, VS Code, Chrome's tab strip, kitty decorations, Claude, KokoBrain, WhatsApp); `activate` vs a real ⌘Tab event order; whether synthetic ⌘Tab is ignored; `open -a` vs a Dock click; unknown minimum widths (Todoist, ChatGPT, Chrome, WhatsApp, Herdr); where each app reopens; whether Chrome `--guest`/`--new-window` keep titles and the bundle id; `koko state` latency after a launch; the DWG-06 focus timings; whether pid-posted text reaches koko's prompt; drag pacing and magnet drop accuracy; Automation grants; lock and screensaver under caffeinate.
- Also runs S-harness-00/01 and the 02 crash drill. Output: facts pinned, harness bugs filed as `needs-triage`.

**07 The owner's Dev desk from day zero** (M, the first vertical slice)
- Delivers: D2-01 (fresh, nothing moves), D2-02 (⌃⌥⌘N, prompt, Halves, Herdr by CLI, ↕ stack: the one canonical Dev desk build), D2-03 (does not fit on the MacBook), the seeded templates (§2.5), and the Dev desk `build()` that later families reuse. Tagged `quick`.
- Verify (relay): lint, `--list`, and the `build()` and `holds()` fingerprint on fixtures. Live: 08.

**08 Live run 2** (`ready-for-human`, S). Runs 07 twice on the owner's Mac. Each failure is triaged into a product bug, harness bug or drift before any family Issue is unblocked. Every Issue below is blocked by 08.

**09 Zones by hand** (L): D3-01..03 and D3-06..07 (one display, few owner apps). **10 Accordions, fitting and free frames** (L): D3-04 (from 07's fixture, not rebuilt), D3-05, D3-08..10 (D3-10 step 6 needs the throwaway). D3 as one Issue is too big: 10 scenarios with the heaviest gestures.

**11 Two displays without changing the arrangement** (L): D4-02..09 from a CLI `build()` of D4-base (D4-01's checkpoints fold into `holds()`). **12 A display change** (M): D4-10, the `arrangement` restore entry, the opt-in flag, and a crash-between-flip-and-restore drill for the next live run.

**13 Variants and seats** (L): D5-01..06, with the `noOwnerWindowsOf` rule and the throwaway for P06.e. **14 Templates, rules and relaunch** (M): D5-07..11. D5 as one Issue is too big: 11 chained scenarios with the most panel AX. FX-PRE's `move-workspace` swap can become two `koko new --display` calls, which drops the cli-evolution 15 blocker.

**15 Apps come and go** (L): D6-01, 02, 04, 05, 07, 09 with suite-launched apps only; S-AC-03/06/08 rewritten on the throwaway; owner-app quits behind an opt-in. **16 koko quits, crashes and relaunches** (M): D6-10..12, absorbing D7 day05 steps 5–8 (the two duplicate each other).

**17 / 18 A day in the life** (L each): D7 S-day-01..03 and 04..05, rewritten to start from 07's fixture and to drop what the families own. D7's coverage matrix becomes the dedupe ledger.

For 09–18 the verification shape is the same: the relay runs lint, `--list` and fixture tests of each `build()`/`holds()`, and adds no live checkbox. Live behaviour is checked in 20, or in an extra live run after each pair if the owner wants faster feedback.

**19 Run profiles and the Issue's `E2E:` line** (S): `quick`/`day`/`deep`, `bun run e2e --issue <path>`, and `--history` branch coverage (§2.4). It can ride with 07 if small.

**20 Live run 3, the full suite** (`ready-for-human`). Exit criterion: two consecutive full runs with no harness-caused FAIL, and the leftovers section empty.

**21 Delete the old smoke** (S–M)
- Delivers: delete `scripts/smoke.sh` and `scripts/smoke/*` (the helpers were already ported in 04); port `scripts/smoke/cli.py`, which cli-evolution Issue 10 adds, to an `S-cli` scenario; update every doc that names the smoke (`docs/spec/README.md`, `zones-drag-and-snap.md`, `workspaces.md`, `switching-and-show-all.md`, `bar-bridge.md`, `focus-border.md`, `build-mode-and-templates.md`, `displays.md`, `send-and-hotkeys.md`, `windows-come-and-go.md`); and update the cli-evolution Release gate item 9, which runs the smoke. D7 §3's replacement map is the checklist.
- Verify (relay): `rg -n 'smoke' docs scripts` shows nothing live, and the Swift checks pass.
- Blocked also by cli-evolution 10 **and** the recorded cli-evolution Release gate. Item 9 must run on the old smoke first, or the owner rewrites it to `bun run e2e --only S-cli`.

**22 A home for the manual checks** (`ready-for-human` for the A/B choice, then an S agent task)
- Delivers: `docs/manual-checks.md` (D7 option A) and D4's `--manual` mode (print the step, wait for Return, run the same checkpoints, with 02's backup around it). It lists unplug/lid, the fn key, the colour well, the Accessibility grant, tiling, a reboot and a real ⌘Tab. My lean: A plus a short per-release `ready-for-human` copy (D7's hybrid), because the relay never picks up B.

### Too big for one relay build
D1 as one Issue (split into 01–05). D3, D4, D5, D6 and D7, each as one Issue (split into pairs above). Watch 02 and 04: both are near the limit. If the relay's first build of either runs out, split 02 at the 02a/02b line, and split 04 into keys+session vs mouse+windows.

### cli-evolution blockers at a glance
- Harness hard requirements: 01, 03, 04, 07, 09 (02 comes in with 03). The run refuses without them, so 06 waits for all five to be installed.
- cli-evolution 11–15 depend on its Issue 10, so 13, 14 and 15 (and the soft rows) also wait for cli-evolution 10.
- cli-evolution 01 is in progress (git log), so real-e2e 01 and 04 can start now; 02 and 03 start once cli-evolution 03/04 land.


## 4. Owner decisions this review adds

1. Quits in v1: only suite-launched apps (my recommendation), or D1's owner-app quits with checks? Chrome never quit?
2. May the suite build `KokoE2EWindow` for path checks, keeping real apps for the story scenarios?
3. Typing: pid-posted text plus AX-pressed buttons, never Return through the HID tap. OK?
4. D4-10 opt-in until one supervised crash-and-restore drill, or AFK by default as D4 proposes?
5. On an owner-abort, leave suite-launched apps running (my recommendation) or quit them?
6. Budget: accept `day`/`deep` profiles instead of one 60-min run?

What I did not check: nothing was run, and no code was read beyond what the design docs cite. The Chrome session, guest-window, screensaver and `CGEventPostToPid` behaviour above are from memory and must be confirmed on the probe run (Issue 06).
