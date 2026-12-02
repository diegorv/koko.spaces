# Bar bridge

Status: ready-for-agent

The owner's status bar (sketchybar-v2, in the owner's dotfiles) shows one pill per workspace, highlights the active one, shows the apps in each, and switches workspace on a click. It already has a koko backend, built against the contract below. koko does not yet give it anything to read. This feature adds the smallest bridge that does it, ahead of the CLI: a snapshot file, a change notification, a switch URL, and a top inset so windows do not cover the bar. Why it runs before the CLI, and the two rule exceptions it takes, are in [ADR-0009](../../../docs/adr/0009-bar-bridge-before-the-cli.md).

## Problem Statement

With koko as the window manager, the bar's workspace pills stay frozen, and every koko window covers the bar. The bar has no way to learn which workspace is active, which apps each one holds, or that something changed. It also has no way to switch workspaces. The CLI that would answer this is several batches away ([cli-control](../cli-control/spec.md)), and it still would not push a change to the bar.

## Solution

- koko writes a small JSON projection of the desk, `snapshot.json`, next to `state.json`, whenever the projection changes.
- Right after each such write, koko posts a distributed notification. sketchybar turns a distributed notification into one of its own events with no helper process, so the bar repaints at once.
- A `koko://switch?number=N` URL switches workspaces, as the ⌃⌥⌘N hotkey does. The bar's pills open it.
- A `barTopInset` defaults key shrinks each display's visible frame from the top, so zones start below the bar.

## Contract

The bar's side is merged in the dotfiles and reads exactly this. A change here is a change in both repositories.

**Snapshot file.** `~/Library/Application Support/dev.diegorv.koko-spaces/snapshot.json`, written atomically (SW-33), after `state.json` and before the notification. Workspaces come in koko's order (by number, then creation).

```json
{
  "protocolVersion": 1,
  "pid": 68444,
  "ready": true,
  "active": 4,
  "workspaces": [
    { "id": 1, "number": 1, "name": "Workspace 1",
      "apps": [{ "bundleId": "com.google.Chrome", "appName": "Google Chrome" }] },
    { "id": 4, "number": 2, "name": "Workspace 3", "apps": [] },
    { "id": 7, "number": null, "name": "Overflow", "apps": [] }
  ]
}
```

- `pid` is koko's process id. The bar treats a snapshot whose pid is not running as offline, so a crash never leaves the bar showing a stale desk.
- `ready` is false until `desk.active` is set, the first `launched` event. The bar ignores a snapshot that is not ready, so an untrusted cold start never paints as "no workspaces".
- `active` is a workspace id, not a number. `id`, `number` and `name` are independent: in the example the workspace on ⌃⌥⌘2 is named "Workspace 3".
- `number` is null, or absent, for an unnumbered workspace; the bar skips both.
- `apps` holds the distinct apps of the workspace's members. `appName` is the name macOS shows for the app, the one `lsappinfo` reports as `LSDisplayName` and sketchybar's `front_app_switched` passes. The bar keys its icons by it.

**Change notification.** The distributed notification `dev.diegorv.koko-spaces.deskChanged`, no payload, posted with `deliverImmediately: true` after each snapshot write. The bar registers it with `sketchybar --add event koko_desk_change dev.diegorv.koko-spaces.deskChanged`.

**Switch URL.** `koko://switch?number=N`, N in 1...9, is handled as `Event.switchToNumber(N)`, the same event as the ⌃⌥⌘N hotkey. koko acts on it only while `Engine.trust` is `.trusted`. The scheme is declared in [`Bundle/Info.plist`](../../../Bundle/Info.plist).

**Top inset.** The defaults key `barTopInset` in koko's domain (`defaults write dev.diegorv.koko-spaces barTopInset 54`), in points, default 0. koko subtracts it from the top of each display's visible frame. The owner sets 54, the gap AeroSpace kept for the bar.

## Premises tested

Checked on 2026-11-19 from the dotfiles side with a throwaway SwiftUI `MenuBarExtra` app shaped like koko (`LSUIElement`, an `@NSApplicationDelegateAdaptor` delegate), temporary sketchybar items, and the running koko build. Everything was removed afterwards.

| Premise | Result |
|---|---|
| sketchybar receives a distributed notification posted by a menu-bar app | Yes, 35–300 ms from post to the bar's script |
| The delegate's `application(_:open:)` receives a custom-scheme URL under `MenuBarExtra` | Yes, with the app in `~/Applications` and registered with LaunchServices. From `/private/tmp` the scheme was not registered and `open` failed with `kLSApplicationNotFoundErr` |
| `open -g <url>` brings the app to the front | No, nor did `open` without `-g`, for an app with no windows |
| From the click to the notification reaching the bar | About 100 ms |
| koko's parking fires sketchybar's `space_windows_change` | No: two koko switches fired none, so the bar cannot see a switch without this bridge |
| A koko switch fires `front_app_switched` | Yes, once per switch, so the bar takes the focused app from macOS, not from koko |
| Without an inset, koko windows cover the bar | Yes, seen in screenshots |

## User Stories

1. As the owner, I want the bar to light the active workspace's pill within a second of a koko switch, so that the bar tells the truth.
2. As the owner, I want each pill to show the apps of its workspace, so that I can tell workspaces apart at a glance.
3. As the owner, I want a click on a pill to switch to that workspace, so that the bar is also a switcher.
4. As the owner, I want windows to start below the bar, so that the bar is never covered.
5. As the owner, I want a koko that crashed or is not trusted yet to leave the bar as it was, never empty, so that a bad moment does not look like lost workspaces.

## Implementation Decisions

- The snapshot is a pure projection of `WorkspaceState` in KokoCore, built like [`StatusMenuModel`](../../../Sources/KokoCore/StatusMenu/StatusMenuModel.swift), never the runtime-state codec. Its shape is a subset of the read model the CLI plans ([cli-control spec, Read model](../cli-control/spec.md#implementation-decisions)), so the CLI can reuse it.
- The app name is resolved in KokoPlatform and passed in, so KokoCore stays pure (SW-14, SW-43).
- The Engine writes the snapshot in `persist`, after `state.json`, and posts only when the projection differs from the last one it wrote. A title-only change cannot change the projection, so it writes nothing.
- The snapshot is an export: koko never reads it back. It is versioned by `protocolVersion`, has no `schemaVersion`, no migration and no `.bad` copy ([ADR-0009](../../../docs/adr/0009-bar-bridge-before-the-cli.md)).
- `barTopInset` is read once at launch from the composition root and passed to [`LiveDisplayProvider`](../../../Sources/KokoPlatform/Displays/LiveDisplayProvider.swift). Changing it needs a koko relaunch.
- The URL check for trust lives where the URL arrives, in the app delegate; `switchToNumber` itself is unchanged.

## Testing Decisions

- The projection, the inset arithmetic and the URL parser are pure and tested in KokoCoreTests (SW-23, SW-20).
- The Engine's write order and when it posts are tested with fakes for the snapshot file and the notifier (SW-22), like [`EngineRuntimeStateTests`](../../../Tests/KokoPlatformTests/EngineRuntimeStateTests.swift).
- The live notifier gets one live post-and-receive test, like [`LiveSystemNotificationCenterTests`](../../../Tests/KokoPlatformTests/LiveSystemNotificationCenterTests.swift).
- URL delivery, the inset on real windows and the bar's behaviour are checked by the owner on the machine (SW-24, [Issue 05](issues/05-bar-works-end-to-end.md)).

## Out of Scope

- The CLI, its socket and its `watch` stream.
- Workspace names in the bar's pills, and a pill for an unnumbered workspace (the bar's choice, not koko's).
- A per-display snapshot: one desk across displays ([ADR-0007](../../../docs/adr/0007-one-desk-across-displays.md)).
- A `settings.json`. The inset moves there when one exists ([ADR-0009](../../../docs/adr/0009-bar-bridge-before-the-cli.md)).

## Open questions

- Does `appName` match `lsappinfo`'s `LSDisplayName` for every app the owner runs? A mismatch shows a generic logo or no highlight in the bar. [Issue 05](issues/05-bar-works-end-to-end.md) checks it.
- Does [`scripts/install.sh`](../../../scripts/install.sh) (`ditto` then `open`) register the URL scheme, or does it need an `lsregister -f` call? [Issue 05](issues/05-bar-works-end-to-end.md) checks it.
- MVP 02 adds members whose app is not running. This feature lists only members with a window; the owner chose that MVP 02 lists their apps too, with a `missing` flag on each app entry ([mvp-02-apps-come-back Issue 07](../mvp-02-apps-come-back/issues/07-the-bar-snapshot-lists-missing-apps.md)).

## Tickets

In [`issues/`](issues/), numbered in the order they can run. 01 and 04 are independent, 03 needs 02, and 05 is the owner's check on the machine after all four.
