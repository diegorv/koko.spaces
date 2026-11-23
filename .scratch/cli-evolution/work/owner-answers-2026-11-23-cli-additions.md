# Owner answers, 2026-11-23: CLI additions

The owner's answers to the questions in [cli-additions-decision.md](cli-additions-decision.md), which follows [aerospace-cli-comparison.md](aerospace-cli-comparison.md). Every answer took the proposal as written. [spec.md](../spec.md), Issues 03, 08 and 10, and the new Issues 11-15 carry them.

## Taken without a question

- **A1:** `koko state` shows every variant's zones and seated apps (Issue 03).
- **A2:** `koko templates` prints each template with its zones (Issue 08).
- **A3:** the skill picks templates and variants by their contents (Issue 10).

## Answers

1. **Reading app rules and preferred displays:** yes, `koko rules` (Issue 11).
2. **Writing app rules and preferred displays:** yes, `rule-set`, `rule-remove` and `prefer` (Issue 11). Hotkeys, border, inset and accordion padding stay out.
3. **Variant add, rename and delete:** yes, with `--yes` required on `variant-delete` (Issue 12).
4. **Seats with no window:** yes, `seat` and `unseat` (Issue 13). No app is launched and no window moves.
5. **Overwriting a template:** yes, `koko save <name> --overwrite` (Issue 08). Built-ins are never overwritten.
6. **Focus by key:** yes, `koko focus <window-key>` (Issue 14).
7. **Display names:** yes, `displays[].name` in `koko state`, read only, with no name selector (Issue 03).
8. **Move a workspace to a display:** yes, `koko move-workspace <workspace> --display <display>` with `--display` required (Issue 15).
9. **`changed` for settings writes:** yes, `changed: true` when a command wrote settings (Issue 08, and Issue 11 for the rule commands).
10. **Order:** Issues 11-15 run after Issue 10, and each adds its lines to the skill.
