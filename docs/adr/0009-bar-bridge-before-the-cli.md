# 9. A bar bridge before the CLI

Status: accepted

## Context

The owner's status bar needs three things from koko: the desk (which workspace is active, which apps each holds), a signal when it changes, and a way to switch. The CLI planned in `.scratch/archive/cli-control/` gives the first and the third, but it comes after MVP 02, the template-with-apps slice and the CLI-prerequisites batch. It also has no push: its `watch` is a long-lived stream, and the bar runs one short process per event. The probes behind `.scratch/bar-bridge/spec.md` showed that sketchybar can listen to a distributed notification directly, that a koko-shaped menu-bar app receives a custom-scheme URL without coming to the front, and that koko's parking fires none of sketchybar's own window events.

## Decision

Build a small bridge now (`.scratch/bar-bridge/`), ahead of the CLI:

- A pure projection of the desk, written as `snapshot.json` next to `state.json` after each write that changes it. It is an export: koko never reads it back. So it carries `protocolVersion` instead of `schemaVersion`, with no migration and no `.bad` copy: an exception to SW-35.
- A distributed notification, `dev.diegorv.koko-spaces.deskChanged`, posted after each snapshot write.
- A `koko://switch?number=N` URL for launchers, the bar being one, handled as the ⌃⌥⌘N hotkey and only while trusted.
- A `barTopInset` setting that shrinks each display's visible frame from the top. It began as a defaults key, an exception to SW-34, and now lives in `settings.json` next to `state.json`, with the focus border's colour and width. On the first launch without `settings.json`, koko copies the `barTopInset`, `focusBorderColor` and `focusBorderWidth` defaults keys into it once and never reads them again; a later `defaults write` has no effect.

The contract is shared with the dotfiles' `.scratch/sketchybar-v2b/spec.md`; a change to it changes both.

## Consequences

- The projection is a subset of the CLI's planned read model, and its compare-before-post is where the CLI's revision can start. The CLI can reuse both.
- If the CLI later serves the same state, the snapshot file and its writer can go, and the bar can read `koko state` instead. The notification stays: it is the only push the bar can use.
- The URL is unauthenticated: any local process can switch workspaces. It does no more than the hotkey.
- `apps` lists only apps that have a window. The owner decided on 2026-11-20 that the bar never shows missing apps, even if missing-app members are built later ([MVP 02 scope](../decisions/mvp-02-scope.md)) (ADR-0015 replaced missing-app members with waiting places, which the bar never lists).
