# Owner answers, 2026-11-23

The owner's answers on the decisions in `spec.md` and the proposals in [restructure-review.md](restructure-review.md). Where they differ from the review, these win.

## Structure

- Keep Issues 01-10 as they are; no merges.
- Issue 11 (the owner's check on the machine) becomes a "Release gate" section in the spec.

## Owner calls

- **K1, CLI skips the prompt and build mode:** yes. `koko new` creates the named workspace directly; `koko template` and `koko variant` apply outside build mode. The hotkeys keep the prompt and build mode.
- **K2, `koko save`:** include it, as roadmap decision 9-order says. It saves the focused display's zones as a user template, without the prompt. It goes into Issue 08.
- **K3, `zone --window` records the seat:** yes, as ⌃⌥⌘F-n does.

## Confirmed defaults

- **Busy: act as the hotkey does.** No `busy` refusal for a drag, an open prompt or a pending desk re-assert. A CLI command does what the same hotkey's event does in that state: if the reducer closes the name prompt, so does the CLI; if it ignores the event, the reply is a no-op. This replaces the spec's recommended "refuse with busy".
- `send --window` and `zone --window` do not move keyboard focus. The front-window forms and `switch` focus as their hotkeys do.
- `koko state` with koko not running falls back to `state.json`, as today.
- The verify gap stays a stated limit in the skill; no `--wait` and no stuck-window field.
- No `--display`: the focused display (ADR-0010). The reply names the display used.
- `switch` to a workspace shown on another display moves focus only, with `focusOnly: true` (ADR-0010).
- Workspace selector: `1`-`9` is a number, `id:<n>` an id, anything else a name, exact and case-insensitive; a shared name is `ambiguous`.

## Review cuts

- Approved: Issue 11 becomes the spec's Release gate.
- Not approved, stay in the plan: the generic `EngineResolution`/`refine` and the reply's `messages`; `--offline`; the revision key as specified (not the lazy key).
