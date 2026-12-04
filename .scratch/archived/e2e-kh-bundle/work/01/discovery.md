# 01 discovery: a kh window list sometimes names no app

No spec.md for this feature; the Issue holds the evidence. Prior art for pure rows in `kh selftest`: `.scratch/e2e-zones-drag/work/02/`.

## Files that change

- `e2e/native/kh/Windows.swift:66-73` (`bundleOf`): when `NSRunningApplication(processIdentifier:)` gives no bundle id, read the process's executable path with `proc_pidpath` (not `NSRunningApplication.executableURL`, which may fail the same way), take the innermost enclosing `.app` with a pure `enclosingApp(ofExecutable:)`, and read its id with `Bundle(path:)`. Null only when there is no `.app` or it has no id. The per-pid cache stays.
- Every other reply that carries a bundle read from a running app goes through `bundleOf`:
  - `e2e/native/kh/Apps.swift:36` (`apps list`), `:45` (`frontmostJSON`), `:52-53` (the activate refusal, so a protected app with an unread id is still refused).
  - `e2e/native/kh/Windows.swift:157` (`readCGFocus` front bundle), `:171` (`focusedJSON`).
  - Already through `bundleOf`: `windows list` (`CGWin.json`), `focusRead`, `keys post` pid bundles, `Mouse.swift` refusals.
  - `Mouse.swift:89` (a Dock item's bundle from its AXURL) is not a pid lookup; unchanged.
- `e2e/native/kh/SelfTest.swift`: rows for `enclosingApp`: an app's main executable, a helper in a nested `.app` (Chrome's helper path), a bare binary (`/usr/bin/...`), plus a path whose last component ends in `.app` but is the executable itself.

## Plan

1. Selftest rows first (compile fails without `enclosingApp`), then the function, then the fallback in `bundleOf` and the call sites.
2. Build kh (`bun run e2e:build` in `e2e/`), run `e2e/.build/kh selftest`, run `e2e/src/drivers/kh.test.ts` (it runs the compiled selftest), the typecheck.

## Defaults taken

- The `.app` match is by path component suffix `.app`, directories only (the last component is the executable).
- The bundle id is read from the `.app`'s Info.plist through `Bundle(path:)`, not LaunchServices, since the unknown failure may be in LaunchServices.

## Risks

- Why the lookup fails stays unknown; if `proc_pidpath` also fails in that process, the bundle is still null. The live check (criterion 3) runs after the merge.
- The build cannot read other processes, so only the pure path rows and the compile are checked here.
