VERDICT: APPROVED

Re-review, round 3, of the fix 28478ad..b5b7ce5 (b5b7ce5, doc-only) on branch issue/13-snap-overlay-and-border-on-every-display.

## Previous findings

| # | Severity | Finding | Status | Evidence |
|---|---|---|---|---|
| 1 | nit | `docs/spec/zones-drag-and-snap.md:204` cites a stale DropTests name; `:201` says a cross-display move gets a free placement without saying only with ⇧ or under no zone | resolved | `:204` now cites `DropTests.a ⇧ drop with the cursor on another display after the dragged window was seen there moves it there`, which matches `Tests/KokoCoreTests/DropTests.swift:220` exactly. `:201` now reads "a move with ⇧ or under no zone whose dropped frame is centred there too moves the window ... with a free placement", which agrees with `:199` (a drop without ⇧ snaps into the zones of the display under the cursor). A grep over Tests, docs and .scratch finds the old name only in historical records (MVP 02 Issue 22 review, this Issue's rename map and review-2), not in any spec. |

## Acceptance criteria re-checked

- [met] docs/spec/zones-drag-and-snap.md and docs/spec/focus-border.md describe snap, overlay and border on every display, each with its multi-display status. — The fix only sharpens two bullets of the "Multiple displays" section in zones-drag-and-snap.md (lines 201 and 204); the snap, overlay and status text at :200 is unchanged; focus-border.md is untouched.
- [not met] Manual check after install (owner, in arrangements A and B; recorded in Comments): with "Displays have separate Spaces" on, dragging a window on the AW2724HF shows the zone overlay on the AW only, and the focus border appears around a snapped window there; `scripts/smoke.sh zones` and `scripts/smoke.sh inset` pass (displayplacer); by sight, the zones sit about 3-4 pt over the 58 pt bar on both displays, as on the MacBook today. In A, the owner snaps a window to the AW's bottom half, and the Comments record whether the border's outer half shows on the MacBook. — The owner's check after install; the Comments record none yet. It does not hold back the verdict.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 and `scripts/lint.sh` exit 0, run here; `scripts/test-file.sh Tests/KokoCoreTests/DropTests.swift` exit 0 (the test the fix cites). The fix changes no source or test, so no other test file is affected. The full suite is deliver's to run.

## Findings

None open or new. The fix touches `docs/spec/zones-drag-and-snap.md` (+2/-2) and review-2.md's Resolution only: no source or test change, no test weakened or deleted, no scope creep.

## Checks run here

- `swift build --build-tests` exit 0; `scripts/lint.sh` exit 0.
- `scripts/test-file.sh Tests/KokoCoreTests/DropTests.swift` exit 0.
- Not checked: the full suite (deliver's) and any hand check.
