# Issue 19 discovery

Docs only: no source or test file changes.

## Files that change

- `docs/manual-checks.md` (new): "Rules for every check", then checks 1–11, each with the seven parts.
- `docs/spec/README.md:25`: one line after the `hand-checked` bullet.
- `docs/spec/README.md:70`: one sentence after the "Not checked by hand: …" sentence (it ends "…with the AW2724HF main."). Nothing else in that paragraph.

## Plan

1. Write the page from the Issue's list, copying each **Expected** from the spec sections it names (read: displays.md:177, :205; switching-and-show-all.md:125-151, :177, :193-225; send-and-hotkeys.md:216; focus-border.md:23; permissions-and-setup.md:7-126; menu-bar-and-login.md:23, :74, :82, :130, :146; persistence-and-recovery.md:39-110; zones-drag-and-snap.md:23, :99; cli.md:41, :193-239).
2. Links from `docs/` use `spec/<file>.md#<anchor>` and `../.scratch/<feature>/…`. Anchors follow GitHub's rule (lower case, punctuation and ⌘ dropped, spaces to `-`).
3. Run the six shell checks from the Issue, plus an anchor check of my own.

## Last done, checked against the records

- 1 and 2: the Issue says mvp-03 Issue 07's Comments. They record only that `smoke.sh unplug` / `unplug --lid` were **not** done (2026-11-22, "need the owner at the Mac"); mvp-03 Issue 17's Results is still the placeholder, dwg Issue 21 criteria 3–4 unticked. Older record found: `docs/decisions/mvp-02-scope.md` "Checks on the real Mac, 2026-11-20" (unplug/replug with a window parked, lid close and open), on code before MVP 02 and MVP 03. Written as that, with "not recorded" for MVP 03's per-display rule.
- 3: not recorded (displays.md "A display change while you drag": not hand-checked).
- 4: not recorded (dwg Issue 06 Comments 2026-11-22/23: key code 122 synthesized, physical fn press open).
- 5: not recorded (mvp-02 Issue 13 Comments: "the colour well is not driven"; dwg 21 criterion 1 unticked).
- 6, 7, 8: mvp-01 release gate passed 2026-11-19 22:32 (`.scratch/mvp-01-one-display/ledger.md:131`), no per-item notes. cli-evolution gate item 6: not recorded (no `work/release-gate.md` exists yet).
- 9: mvp-01 gate item 6 (2026-11-19, one display). mvp-03 Issue 18's hand checks of 2026-11-22 *activated* Terminal by script, not a real ⌘Tab: two displays with a real ⌘Tab not recorded.
- 10: 2026-11-23, not reproduced (dwg Issue 16 Comments). Confirmed.
- 11: not recorded (cli-evolution ledger 2026-11-24: "release gate 8 hand check pending (owner)").

## Defaults taken

- Check 3 (a): the Issue's step "leave show all with ⌃⌥⌘0" does not match the as-built code. Show all is not a toggle (`WorkspaceState+ShowAll.swift`; switching-and-show-all.md "Show all": "Pressing show all again changes nothing"), and a display change itself ends show all ("How show all ends"). The page's steps read the menu bar label after the unplug and, if show all still shows, end it with a switch to the shown workspace. **Expected** says the unplug ends show all, as built. Not a criteria conflict: criteria ask for as-built Expected text.
- Check 11 Record: the cli-evolution gate names `work/release-gate.md`, which does not exist; the page names it in code, not as a link, so the link check holds.
- T3 Code's process name in check 10 stays a placeholder, with a read-only way to list process names.
- Check 6 tells the person to end with the permission granted: quitting while revoked leaves parked windows parked (persistence-and-recovery.md "Quitting while the permission is revoked"), and rule 4 quits koko.

## Risks

- Hand-computed anchors: checked with a script against each heading.
- macOS labels: written as the spec writes them ("Desktop & Dock", Accessibility list); the System Settings path for Accessibility is from the Issue (from memory).
