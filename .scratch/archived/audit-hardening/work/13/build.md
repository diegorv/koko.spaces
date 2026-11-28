# Issue 13 build

Regression commit 33d245e queued reorder, renumber or delete behind a held runtime write, followed each with a CLI edit and a Settings edit, then observed a new Chrome window. Nine assertions failed across membership, focus, display switching and consistency with the decoded temporary settings file.

Number changes now synchronize the reducer before another event can run. Queued Settings synchronization reads the current settings when it executes. The three interleavings and the serial, dry-run, no-op and stale-revision controls passed in the 112 Engine request and settings tests. Owner E2E sign-off uses presets-03.
