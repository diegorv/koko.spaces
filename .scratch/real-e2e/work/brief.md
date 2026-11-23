# Brief: a real e2e suite for koko.spaces

Shared context for every agent designing this suite. Read it whole.

## What the owner asked (translated from Portuguese, 2026-11-23)

The owner is unhappy with the current e2e checks (`scripts/smoke.sh` + `scripts/smoke/*`): "they switch between workspaces a lot without doing anything and I can't even understand what is being tested". They want a REAL e2e suite with REAL scenarios and REAL apps:

- koko starting from zero workspaces (a fresh state).
- Create a workspace, split it into two halves; Herdr on the left half; GitHub Desktop and VS Code on the right half, both in accordion mode.
- Create a workspace for a specific display, put an app in a workspace of that display.
- Move apps between displays, arrange a workspace.
- Create presets, apply presets.
- Put apps in zones, resize, close apps, allocate again, rearrange.
- "Sometimes I put two different Chrome windows in different workspaces, sometimes I alternate between apps, sometimes Claude desktop is alone, sometimes it shares 50/50 with Chrome."
- Cover drag apps, resize zones, etc., as far as it makes sense on the real Mac.
- "Don't assume anything, but think of variations that MAKE SENSE IN REAL SCENARIOS."
- Every scenario must be understandable: a reader of the report must know what was tested and why, from the report alone.

Apps the owner uses daily: Herdr, kitty, VS Code, GitHub Desktop, T3 Code (beta), Claude (desktop), WhatsApp, Google Chrome, Finder, ChatGPT (bundle com.openai.codex per research), KokoBrain, Todoist.

Desk: MacBook Air (main, 1470x956 @2x, origin 0,0) + Alienware AW2724HF external (1920x1080 @1x at -242,-1080, above the MacBook: "arrangement A").

## Owner decisions (binding)

1. **Herdr is NEVER closed or quit** (it hosts the live Claude session that runs the suite). It may be moved/snapped like any window. No key except koko's own global hotkeys may ever reach Herdr; any typing must first verify which window has the keyboard.
2. **May quit and reopen any app except Herdr and T3 Code.** Before quitting an app that was already running before the suite, check for unsaved work / risky state and skip with a CHECK if unsure; relaunch at the end every app that was running at the start.
3. **"Presets" means both**: variants with seats (apps per zone, ⌃⌥⌘L / build panel / `koko variant`) AND the owner's own templates (Save as template…, apply to another workspace, rename/overwrite).
4. **State: backup and restore.** The suite copies `~/Library/Application Support/dev.diegorv.koko-spaces/{state.json,settings.json}`, runs from a fresh state, and at the end quits koko, puts both back byte for byte and relaunches. One command restores after a crash; a preflight refuses to start while an old backup is pending.
5. **Runs AFK** (owner away from the Mac), about 30–60 minutes, owner reads the report. Steps that need hands (plugging the display, closing the lid, granting Accessibility) are out of the AFK suite.
6. **Stack: Bun + TypeScript**, like the owner's earlier suite at `/Users/diegorv/dev/workspace-ai/aeroespace-spaces/test/e2e` (see research 05). Native work (CGEvent keys and drags with held modifiers, AX frames) goes through small Swift helpers; `agent-desktop` (research 06) may be used for reading windows/displays, screenshots, and clicking koko's menu/panels.
7. **Replace and delete `scripts/smoke.sh` and `scripts/smoke/*`** once the new suite covers every check worth keeping. Port the good Swift helpers.
8. **Depend on the socket CLI** from `.scratch/cli-evolution/` (spec.md; Issues 01–15, all `ready-for-agent`, NOT built yet): use `koko state` (live, with revision), `koko ping`, and the mutation commands for setup and for waiting on revisions instead of sleeping. Real gestures (hotkeys, drags, panel clicks, app launches/quits) are used whenever the gesture is what the scenario tests. The e2e tickets are blocked by the cli-evolution Issues they need.

## Facts from research (see `.scratch/real-e2e/work/research/01..10`)

- Fresh state = no `state.json`: koko creates "Workspace 1" (Halves) on the main display and a "Workspace N" for every other connected display; existing windows become free members, nothing moves. Delete `settings.json`'s `variants` too (or the whole file) for a clean start.
- Missing apps / closed-app policy / fingerprint re-match are NOT built: when an app quits, its members are forgotten; on reopen a window joins the workspace shown where it opens, unless a seat or an app rule sends it elsewhere. Seats outlive windows.
- Zone layout editor is NOT built. Built: zones, templates (Full, Halves, Thirds, 60/40, 40/60, Quarters, Priority), dividers (magnet 0.02 to 1/4,1/3,1/2,2/3,3/4; min side 0.1), accordion (padding 30 pt), variants, seats, app rules, preferred display, workspace move ⌃⌥⌘→/←, ⌃⌥⌘F1–F9 snap, cycle zone ⌃⌥⌘C, cycle variant ⌃⌥⌘L, show all ⌃⌥⌘0, back ⌃⌥⌘B, focus border, events log (unified log, subsystem dev.diegorv.koko-spaces, category events, `.info` — needs `log stream --level info`; HUD text is private there).
- Min widths known: GitHub Desktop 960 pt, KokoBrain 800 pt, Claude 600 pt. Electron apps report frames late (up to ~5 s). Parked y lands 27–51 pt higher than asked. sketchybar bar top inset 54 pt on the owner's desk (`barTopInset`).
- Real-desk pains: maximized Chrome and KokoBrain title bars not grabbable by a fixed-point drag (use ⌃⌥⌘F-n or `koko zone`); a key sent without a focus check once snapped the owner's Chrome; first per-display switch after a display change was sometimes lost (Issue 22); F1–F9 are media keys on the MacBook keyboard (synthesized key codes avoid fn).
- Single-window apps: T3, Claude, WhatsApp, ChatGPT, Todoist, KokoBrain, GitHub Desktop. Multi-window: Chrome, Finder, VS Code, kitty.

## Scenario format (every design doc uses it)

```
### S-<family>-<nn>: <title in plain words>
Story: why the owner does this on a normal day (one or two sentences).
Catches: the class of bug this would catch (cite a real past bug from research 09 when one exists).
Start: the desk before the scenario (displays, workspaces, which apps/windows where). Built by: fixture steps (prefer CLI).
Steps: numbered. Each step = one user-level action + the driver (hotkey / drag / panel click / menu / app launch-quit / koko CLI) + why that driver.
Checkpoints: after each meaningful step, what must be true, observed how (koko state field, AX frame with tolerance, events log line, screenshot for the report). No step without a checkpoint unless it is pure setup.
Never: anything this scenario must not touch.
Cost: rough seconds. Flake risks and how the step waits (revision / frame-stable poll, never a bare sleep).
```

Rules for scenarios:
- No switch without a reason the owner would recognise, and no switch without a checkpoint on what came back where.
- Prefer a few long, realistic flows that build on each other over many tiny tests, but each checkpoint must be named so a failure says exactly what broke.
- Every scenario states what it leaves behind for the next one, or cleans up.
</content>
</invoke>
