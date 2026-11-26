# Proposed decision for variant recovery

Approved by the owner on 2026-11-26. The adopted contract is in docs/spec/persistence-and-recovery.md.

A numbered workspace has a full arrangement in `state.json` and a smaller, editable definition in `settings.json`. Koko should record, with the durable runtime write, the last confirmed settings definitions and their workspace identities, together with the latest intended definitions. Compare decoded definitions, including their order, zones, accordion marks and seats. An edit to an unrelated preference or to JSON formatting leaves the definitions equal.

| Settings on relaunch | Action |
|---|---|
| Matches the latest intended mirror | Confirm the write. Retain runtime placements and all display configurations. |
| Still matches the last confirmed mirror for a workspace with a pending change | Keep the saved runtime arrangement and repair the stale settings entry. |
| A numbered entry differs from both and the workspace still owns that number | Preserve both original files first. Apply the edited entry to that workspace using the existing offline-edit rules. Apply only entries with independent edits. |
| An independently edited entry refers to a number that changed owners while its mirror was pending | Preserve both originals. Keep the arrangements with their runtime workspace identities and report the conflicting number and recovery copies so the owner can reapply that edit. |

For example, suppose Koko renames Dev to Code and the settings write fails. If settings still says Dev, the next launch retains Code, including placements on a disconnected ultrawide. If the owner changes Dev to Design while Koko is closed and the workspace still owns its number, Design wins by the existing offline-rename rule. The saved pre-reconciliation runtime file retains the recoverable Code arrangement. The same whole-entry rule covers variant deletion, reordering, zone edits, accordion marks and seats. Unedited entries keep all their runtime memory. On an exchange of workspace numbers 1 and 2, stale entries are rewritten to match the new owners. A workspace that loses its number keeps its variants in runtime.

For existing files without write evidence, matching definitions establish the first baseline. On disagreement, first archive byte-for-byte copies of both originals in a new recovery location, then apply the existing offline-edit behavior and report where the originals were kept. If either copy cannot be preserved, leave the originals intact and report the failure. The first launch with settings alone continues to use settings. The first variant remains the one selected on relaunch.

Serialize writes, keeping the latest intended definitions through failure. A failed mirror gets one coalesced delayed retry. Further opportunities are the next actual settings save, next launch, and one final attempt within the existing quit deadline. Repeated failures leave durable pending evidence and an actionable diagnostic. Unrelated settings retain their values.
