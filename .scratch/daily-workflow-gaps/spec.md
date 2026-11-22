# Daily workflow gaps

Four gaps the owner's real day on two displays found on 2026-11-22, in the first run of the "owner's day" scenario (MVP 03 Issue 25, draft in `.scratch/mvp-03-multi-display/work/25/daily-draft.py`) and in the comparison with their AeroSpace setup (`~/dotfiles/aerospace/.aerospace.toml`) and their AeroSpace preset tool (github.com/diegorv/aeroespace-space). Each needs the owner's product decisions before it is built, so every Issue starts as `needs-triage` with its open questions listed.

The owner's day: workspace 1 (Herdr, VS Code, GitHub Desktop: Herdr on one side, the other two stacked), workspace 2 (Chrome alone), workspace 3 (KokoBrain and Claude, side by side or stacked), workspace 4 (Spotify alone, on either display), T3 Code in a workspace of its own. Two displays: the MacBook Air and the AW2724HF above it.

| # | Gap | AeroSpace / aeroespace-space equivalent |
|---|---|---|
| 01 | A template change and back puts windows back where they were | variants per workspace (`name`, `default` in presets.toml) |
| 02 | Move the shown workspace to the other display | `move-workspace-to-monitor` (owner answer 9 of MVP 03) |
| 03 | An app's new window opens in its own workspace | `on-window-detected` + `move-node-to-workspace` |
| 04 | A preset seats each app in its zone | presets.toml slots (`app`, `size`, `title`, `which`, gather) |
