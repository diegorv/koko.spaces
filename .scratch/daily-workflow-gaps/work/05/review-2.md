VERDICT: APPROVED

Re-review, round 2, of the fixes in `git diff 81ea260..HEAD` (a41b568, c888e36, 7b2a7bd, 995ad7c) on branch issue/05-an-accordion-zone.

## Previous findings

| # | Severity | Status | Evidence |
|---|---|---|---|
| 1 | major | resolved | `RandomSequenceTests.relaysOutAnAccordionStack` (`RandomSequenceTests.swift:301-350`) counts a restore only of a window shown in the same zone id, placement, workspace, active variant and `Display` before and after, in a zone marked before or after, while that zone's stack (not left alone), its mark or the padding changed. A snap of the window itself (placement changes), a switch (not shown before), a template choice (new zone id), a variant change (active variant changes) and a divider move (stack, mark and padding unchanged) are excluded. `setAccordion` returns `[]` (`WorkspaceState+Accordion.swift:121-129`), so a mark's restores can only come from the pass. Own probe: a `git archive HEAD` copy in the scratchpad with `WorkspaceState+Handle.swift:19` replaced by `_ = before; return effects` fails `accordionRelayouts > 0` (`RandomSequenceTests.swift:280`) with the counter 0 for seeds 1, 42 and 20261117. In the worktree the suite passes (exit 0). |
| 2 | nit | resolved | `accordionWhileBuilding` draws at `< 0.05` (`RandomEvents.swift:245`), the rate of `templateWhileBuilding` (`RandomEvents.swift:212`); the comment says why. RandomSequenceTests and EngineRandomSequenceTests pass at that rate. |
| 3 | nit | resolved | The five doc comments are reflowed with the wording unchanged (`git diff 81ea260..HEAD -- Sources` shows only line breaks moved). |
| 4 | nit | rejection stands | No change was asked; the pass still inserts before the first non-restore effect, matching `Effect`'s order. |

## Acceptance criteria re-checked

- [met] `RandomEvents` draws `.setAccordion` (a zone of the build display, a random direction or nil) while building, and an `accordionRelayouts` counter in `RandomSequenceTests` (events whose effects include a pass restore) is > 0 for every seed. The invariants hold at every step. New draws use the third `SplitMix64`, as Issue 14 did. — `RandomEvents.accordionWhileBuilding` draws `.setAccordion` from `escapes` (the third `SplitMix64`) at 5%; the counter now counts only pass restores: with the pass switched off it is 0 for every seed and the check fails, with it on `scripts/test-file.sh Tests/KokoCoreTests/RandomSequenceTests.swift` exits 0 (4 of 4, every invariant held), and `EngineRandomSequenceTests` exits 0.
- [not met] Manual check after install (agent on the owner's Mac, MacBook Air main plus AW2724HF above, arrangement A, with the owner's real apps; recorded in Comments). The install sets the schema 4 `state.json` aside and starts from zero, so first make workspaces 1 and 3 again. Owner rules (MVP 03 Issue 20): move any app's windows, never close or quit Herdr or T3 Code, quit only apps the check launched, close only windows it opened. Workspace 1 on the MacBook in Halves, Herdr in zone 1, VS Code and GitHub Desktop dropped on zone 2. In build mode, mark zone 2 ↕: both windows are offset 30 pt top and bottom and `koko state` shows zone 2 `"accordion": "vertical"`. A click on GitHub Desktop's visible edge brings it forward and neither frame changes (AX frames before and after). ⌃⌥⌘C alternates them with no frame change. Workspace 3 on the AW2724HF in Full, KokoBrain and Claude, zone 1 marked ↔: both edges show on the AW. Send Claude to a hidden workspace with ⌃⌥⌘⇧ and its digit: KokoBrain fills the zone; send Claude back to workspace 3 and put it in zone 1 with ⌃⌥⌘F1: the accordion is back. Save as template… "Code stack", choose Halves (the marks go), then "Code stack" (the mark is back). ⌃⌥⌘L to another variant and back (Issue 01) keeps the mark. Set Accordion padding to 20 in Settings: the stacks re-lay out at once. Relaunch koko: the marks and frames are kept. Restore the owner's layout afterwards. The existing smoke suite passes (`scripts/smoke.sh setup`, `desk_check`, `parking`, `zones`, `prompts`, `race`). — Not done: the owner-Mac hand check is outside build and review; nothing is recorded in the Issue's Comments yet.
- [met] The typecheck check and the full suite pass. — Typecheck: `swift build --build-tests` exit 0 with 0 warnings, `scripts/lint.sh` exit 0 (run by this review). Targeted tests each exit 0 with `scripts/test-file.sh`: RandomSequenceTests, EngineRandomSequenceTests, AccordionZoneTests, BuildModePanelModelTests, BuildModeTests, VariantDefinitionsTests, ZoneResizeTests, DragTrackerTests, UserTemplatesTests. The full suite is deliver's to run.

## Findings

None open or new. The fixes touch only the test counter, the test generator's rate and doc-comment line breaks; no test was weakened or removed (the counter's `#expect` at `RandomSequenceTests.swift:280` is unchanged and now stricter), and nothing is outside the Issue's scope.

## Other checks

- Typecheck and lint as above, each exit status read on its own.
- Pass-off probe as in finding 1; the worktree was not modified.
- Not checked: the margin at 5% is thin (the fix step measured 1 for two seeds; this review only confirmed > 0), so a later generator change may need the rate raised. The full suite was not run.
