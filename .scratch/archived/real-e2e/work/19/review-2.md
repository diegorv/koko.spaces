VERDICT: APPROVED

Re-review, round 2, of the fixes after d151cd3 (791e931, d769f6a, 13ade0a, 8dd6079, c650e3e) against `.scratch/real-e2e/work/19/review.md`.

## Previous findings

| # | Severity | Status | Evidence |
|---|---|---|---|
| 1 | major | resolved | `docs/manual-checks.md:291` now reads "the row was then seen cut off (`[MVP 01 Issue 29](…)`, wontfix)". The link resolves, and Issue 29 says `**Status:** wontfix`. |
| 2 | minor | resolved | `docs/manual-checks.md:285`: a new Expected bullet for the cut-short row "macOS wind…tiling is on…", linked to `spec/permissions-and-setup.md#not-covered`. That anchor matches `## Not covered` (`permissions-and-setup.md:135`), and line 140 there carries the same wording. |
| 3 | major | resolved | Check 9 Setup notes the AW2724HF's workspace number. Step 4 (`:344`) switches back with ⌃⌥⌘ and that digit before the (b) cases. ⌃⌥⌘1–9 switches the focused display (`send-and-hotkeys.md:15`), and step 4 clicks an AW2724HF window first, so the AW2724HF is the display that switches. Step 9's (b) now hits a shown window. No Expected or Record cites the old step numbers. |
| 4 | major | resolved | Check 8 steps 1–15 (`:303-317`): `before-logout` is diffed against `after-logout`, step 8 sets the desk up again with windows parked, then `before-reboot` is taken, the Mac restarts, and the result is diffed against `after-reboot`. This matches MVP 01 gate item 12 (`.scratch/mvp-01-one-display/spec.md:408`, "Then reboot with windows parked"). Record asks for the four snapshots and both diffs. |
| 5 | minor | resolved | Rule 1 (`:9`) names check 8 as the one exception, the owner's alone. Check 8 Setup says no agent runs it from a live session, and that the person writes down `$B`'s folder. Steps 4 and 11 set `B` and `D` again after each login. |
| 6 | nit | resolved | Rule 3 (`:17`) now uses `command cp -p`, the same as rule 4. |
| 7 | nit | resolved | Check 1 step 16 (`:65`) adds `-empty` to the file names. The fix step also applied the suffix to check 2 step 12 (`:100`), which had the same overwrite. That edit is in scope: the Issue's own file, and it keeps the `displays-lid-closed.json` that check 2's Record asks for. |
| 8 | nit | rejection stands | The finding said no change was needed, and the page's labels match `permissions-and-setup.md`. |
| 9 | nit | rejection stands | The Issue says nothing else in that README paragraph may change. `git diff main...HEAD -- docs/spec/README.md` still shows only the two added sentences (`:27` and `:72`). |

## Acceptance criteria re-checked

- [met] `docs/manual-checks.md` opens with "Rules for every check" holding the eight rules above. Never close Herdr or T3 Code, the pending-e2e-backup check, the backup and the restore come first. — Rules 1–8 are still in order at `:9-38`. Rule 1 gains only the check 8 exception, and rule 3 gains only `command`.
- [met] Checks 1–11 each have Why by hand, Points here, Setup, Steps, Expected, Record and Last done. Each **Expected** is the as-built behaviour, linked to the spec section it comes from. — `rg -c` on the part labels gives 77. Check 7's new bullet is as built ("Not covered", Issue 29 wontfix). Check 8's Expected is unchanged and still matches persistence-and-recovery.md.
- [met] Each check's **Points here** names the release gate items, Issues and spec sections listed in Notes, as links that resolve. — The fixes did not touch any Points here. Every relative target passes `test -e "docs/<target>"` (0 missing), including the new Issue 29 link.
- [met] **Last done** is filled from the records named above, checked against each Issue's Comments. — Check 7's line now agrees with Issue 29's wontfix status. The other Last done lines are unchanged from the first review, where they matched.
- [met] `docs/spec/README.md` links to the page in the two places above, and nothing else in it changes. — The fixes did not touch README.md. `rg -n 'manual-checks.md' docs/spec/README.md` prints lines 27 and 72.
- [met] The checks above pass, and their output is pasted in Comments. — Re-run at HEAD: `rg -c` gives 77, 0 links missing, `rg -n -i smoke` exits 1 with no output, and the README check gives two lines. The build Comment holds the output from f3f8788. The fixes change none of those results.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exits 0, `scripts/lint.sh` exits 0, and `e2e/src/static/scenario-lint.test.ts` gives 3 pass, 0 fail. The branch touches no code or test, and deliver runs the full suite.

## Findings

None open, and none new. No regressions: the diff since d151cd3 touches only `docs/manual-checks.md` and `work/19/review.md`, and it changes no test.

## Not checked

No step was run on the Mac. Two things are confirmed only by reading the spec: that the step 4 switch-back in check 9 leaves (c)'s setup intact, and that check 8's rebuilt desk works.
