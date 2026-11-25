# Crossings, rules and delete say what they change

**Status:** needs-triage

Origin: the 2026-11-24 audit of the CLI and hotkeys (`work/audit-findings.md`, from `.scratch/workspace-move-swap/work/`), after the owner's principle: a command does what it says, never an implicit side effect. Owner's order: fourth of the four audit features.

## The problem

- A window that another app or macOS moves onto another display changes workspace, and its placements are erased in every variant (`WorkspaceState+Observed.swift:515-524`, `moveMember`). Dragging a window across displays is also a workspace change, decided by two different criteria.
- The same outside move of a window is adopted for a free window and undone for a zoned one.
- App rules and preferred displays are kept by workspace number: delete a workspace, create another, and the new one inherits them. A dangling rule is invisible.
- A ruled app's new window switches a display the user never named (preferred, else focused) and takes the keyboard; help and SKILL.md say only "join a workspace". A tab torn out of a ruled browser is moved away from the drop and switches a display.
- `koko delete` puts the deleted workspace's windows into a workspace the user never named (picked by rules or focus), and `--yes` skips the alert that would name it.
- Display changes: a replug takes a workspace back from a display the user switched there; on unplug an empty survivor takes the lost workspace and its `previous` is overwritten.
- A hidden workspace can come back by itself (a left-alone window's comeback, a ruled app's new window) and hide what a move just put there (noted in workspace-move-swap's spec).

## Questions for the owner (Claude's recommendation in brackets)

1. A window moved to another display by another app or macOS: join that display's workspace (today), or stay in its workspace and be put back? [Your own drag joins; a move by another app or macOS is put back, with a HUD line.]
2. A crossing keeps the window's placements in the other variants and configurations? [Yes; only the active placement changes.]
3. Rules and preferred displays follow the workspace, not its number, and `koko delete` removes them (the reply lists what was removed)? [Yes.]
4. A ruled app's new window: switch a display and take the keyboard (today), join without switching, or a per-rule option? [Join without switching or taking the keyboard, with a HUD line; a per-rule `--switch` for those who want today's behavior.]
5. `koko delete` requires `--into <workspace>` for its windows? [Yes; the menu's alert already names one.]
6. Replug taking back a workspace the user moved: keep (ADR-0010) or only when that workspace is hidden? [Only when hidden.]

Once answered, this becomes Issues with tests first.
