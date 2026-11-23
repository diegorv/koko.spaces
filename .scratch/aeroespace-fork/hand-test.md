# Hand test: koko against the aeroespace-space use cases

Run by the agent on the owner's Mac on 2026-11-23, 10:17–10:40, with the owner away. koko.spaces installed at 10:08 from main (Issues 01–14). Displays: MacBook built-in (1470×956, main) and AW2724HF (1920×1080, above). AeroSpace was not running. Input was synthesized with the `scripts/smoke/` tools (`ax`, `drag`, `probe`, `kk.py`), and every result was read from `koko state` and window frames.

settings.json was backed up first and restored byte for byte at the end. The test windows were closed, the test apps quit, and `scripts/smoke.sh desk_check` passed after cleanup.

The owner's real aeroespace-space config (`~/.config/aeroespace-spaces/presets.toml`) holds one preset: workspace 2, `h_tiles`, GitHub Desktop 51.6% and Herdr 48.4%. koko's settings.json already has it as workspace 2's Variant 1 (Herdr, iTerm, t3code in zone 1, GitHub Desktop in zone 2, 50/50).

## Results

| # | Test | Result | Evidence |
|---|---|---|---|
| 1 | Quit and reopen GitHub Desktop | Pass | Back in workspace 2, zone 26, frame (718,-996,960,996). The app may restore that frame itself. `koko state` listed it only after about 20 s (state.json lag). |
| 2 | Gather from a hidden workspace | Pass | KokoBrain and Claude, free in workspace 1, were pulled into workspace 3 by a variant change. A plain switch to workspace 3 gathers nothing, as Issue 04 says. |
| 3 | Cycle variants with ⌃⌥⌘L (3 variants on workspace 3) | Pass, with a finding | Variant 1 → stacked → thirds → Variant 1 cycles. In "thirds by hand" (no seats) both windows land in the first third (490 pt) and overflow: KokoBrain 800 pt wide, Claude 600 pt. Back in Variant 1, both pile up in zone 5. |
| 4 | Accordion ("stacked") | Pass | KokoBrain (0,87,1470,803) and Claude (30,87,1440,803): padding 30 applied. |
| 5 | ⌃⌥⌘F2 puts the focused window in zone 2 | Pass | Claude moved to zone 6, and the seat was written to settings.json. Claude's 600 pt minimum sticks out 14 pt past a 586 pt zone. |
| 6 | App rule Spotify → workspace 4 | Pass | Spotify launched while workspace 3 was shown and opened in workspace 4. The main display followed it to 4. |
| 7 | ⌃⌥⌘→ / ⌃⌥⌘← swap the displays' workspaces | Pass, with a finding | Swap and swap back restore every frame of the seated windows. On the MacBook, GitHub Desktop (960 pt minimum) in a 735 pt half spills 225 pt past the right edge. |
| 8 | DaisyDisk | Works as is | It opens free and koko leaves it alone. Put in a zone, it keeps 838×302 instead of 735×803, with no move loop. No "float this app" rule is needed unless it gets a seat. |
| 9 | Relaunch koko | Pass | Desk, workspaces, variants and the seat from test 5 came back. |
| 10 | Send a second Chrome window by hand (⌃⌥⌘⇧1) | Pass | The window moved from workspace 2 to workspace 1. |
| 11 | Divider at 51.6% | Not run | From code: the magnet snaps within 0.02 of 1/2 (`DragTuning.swift:21`, `ZoneGeometry+Divider.swift:14`), so 51.6% becomes 50%. |
| 12 | Drag into a zone | Pass, by accident | A drag aimed at a Terminal grabbed DaisyDisk lying on top and snapped it into zone 7, recording a seat. A drag at Spotify's top edge +12 pt moved nothing (its custom title bar). |

## Findings

1. **Apps with a minimum width overflow their zone, and koko says nothing.** GitHub Desktop needs 960 pt, KokoBrain 800 pt and Claude 600 pt. Workspace 2's 50/50 fits on the AW2724HF (960 pt per half) and spills on the MacBook alone (735 pt). This is the confirmed gap g-delta-15 "tell the user when a seat fails", and it is probably why the preset used 51.6%.
2. **A seated app that opens on another workspace stays there, free.** Terminal (seated in workspace 1) opened on the AW2724HF and stayed free in workspace 2. Bringing an app to its preset workspace on launch needs an app rule (Issue 03) as well as the seat, where aeroespace-space did both from the preset. A window moved onto a display by Accessibility also joined free, without taking its seat.
3. **A variant without seats piles every window into the first zone.** The thirds variant stacked two windows in a 490 pt zone, both wider than it.
4. **A free window came back narrower after a display swap.** The owner's Chrome window went from 1500 to 1370 pt wide after test 7. That is Issue 15's subject, in progress.
5. **`koko state` lags by up to about 20 s** after an app relaunch (state.json write). It is documented as up to 3 s.

## Not tested

Unplugging a display or closing the lid (needs a person), the three-display desk named in `.aerospace.toml`, gaps (missing in code), and the divider magnet by hand.
