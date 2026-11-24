# 05 discovery: apps, the throwaway window, the throwaway Chrome profile and agent-desktop

Builds on `work/04/` (fake `Proc` of `drivers/kh.test.ts`, `build-native.ts` stamp, guard's `kh` table) and `work/03/` (`koko.ping()`, `events.waitFor`). Only what differs is listed.

## Files that change

- New, as the Issue's **Files**: `drivers/{app-catalog,app-catalog.probed,apps,registry,desktop,wire}.ts` (+tests), `native/kh/Apps.swift`, `native/KokoE2EWindow/{main.swift,Info.plist}`.
- `native/kh/main.swift:9-16,50-70`: `("app", "list"|"activate"|"unsaved")` in `subcommands`, usage lines, `case "app"`. `SelfTest.swift:250`: the protected-bundle row and a KokoE2EWindow-free row set.
- `build-native.ts:13-57`: an app-bundle build for `KokoE2EWindow` (swiftc into `.app/Contents/MacOS/`, plist copy, ad-hoc codesign, stamp over `*.swift` + `Info.plist`); `ensureNative` builds both.
- `core/guard.ts:7-15,75-160`: `GuardContext` gains `owned` (pid → registered and last-read lstart; CG ids), `protectedPids`, `protectedWindows`, `runTmp`; new classifications for `open`, `osascript … quit`, `kill -TERM`, `code`, `codesign`, `plutil`, `agent-desktop` verbs, `kh app`/`windows focus|close`, and swiftc's `.app` output.
- Also (not in **Files**, needed so `kh app` has one TS caller): `drivers/kh.ts` gains `appList`, `appActivate`, `appUnsaved`; `drivers/kh-types.ts` their reply types.
- Existing guard rows that change meaning: `["app","unsaved"]` is no longer an unknown kh subcommand; `kh windows close` with no registry is refused; `open -b com.google.Chrome --args …` (no `-g`/`-n`) stays allowed by the `open -b` shape.

## Plan (one commit each, test first)

1. `app-catalog.ts` + `app-catalog.probed.ts`.
2. `registry.ts`: start snapshot from `ps -A -o pid=,lstart=,comm=` + `kh app list`, `isSuites`, `stillSame`, `register*` awaiting `persist`, `runTmp()`, `guardFacts()`.
3. `kh app` in Swift (`Apps.swift`, dispatch, selftest row) + `kh.ts` methods.
4. `apps.ts` with `chromePreflight` and `preflightInfo` (pure).
5. `desktop.ts`.
6. `KokoE2EWindow` + `build-native.ts`; real `bun run e2e:build` and both selftests.
7. `guard.ts` classifications.
8. `wire.ts`; static checks (`open -a`, `pkill`, … in `drivers/`; no real `open`/`osascript`/`agent-desktop`/`kill` from any fake-Proc test).

## Defaults taken

- `makeDrivers`' `run` is `{ proc, clock }`; `koko` is the koko driver (`ping`, `state`), `events` the events oracle (`waitFor`). The guard facts reach `run.ts`'s guard in Issue 06 through `registry.guardFacts()`.
- `newWindow(app, name)`: the row's `title(name)` is the expected title, matched as a substring of the AX title (apps add suffixes). `launch` takes an optional name (Chrome's launch window title).
- `kitty` and `koko-e2e-window` are quit with `kill -TERM` (several instances share a bundle id, so an Apple Event `quit` could reach the wrong one).
- `ensureNotRunning` of a `suite-only` app (Chrome) gives `{ skipped }`: the owner's Chrome is refused at preflight.
- `preflightInfo` also lists a `dirty` check (its quit is skipped too).
- Menu rows: the workspace number is read from the node's `shortcut` field (last character a digit); the field name is a guess until Issue 07's menu dump. `--screen` index = position in `list-displays`' array.
- The guard's `kill -TERM` rule compares the registered lstart with the one `registry.stillSame` read last (the guard spawns nothing).

## Risks

- Nothing here runs live: `kh app activate`, AX `edited` attribute names, Chrome switch names and hand-off, agent-desktop's snapshot shape (`data.tree`, `ref_id`, `children`) are from memory/docs strings until Issue 07.
- Tightening `open`/`osascript`/`agent-desktop` could refuse an argv a later Issue needs; each refusal names its rule.
- The Issue 03 (runner hook) and Issue 02 (owner step) comments stay open: this Issue does not touch `dsl/runner.ts`, `run.ts` or `safety/owner.ts`.
