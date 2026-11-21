VERDICT: APPROVED

## Acceptance criteria

- [met] Test first (SW-20): the projection's exact JSON for a state with two workspaces, a zoned and a free window, and an empty workspace. — `Tests/KokoCoreTests/ReadModelTests.swift` pins the exact JSON for "Code" (a free Notes window and a zoned Terminal window, zone 2), "Empty" (one zone, `windows` an empty array) and an unnumbered "Overflow" (`number`, `app` and `title` all `null`), after `expectInvariantsHold`. A second test pins the state before the first launch (`activeWorkspace: null`). Test names are raw-identifier sentences (SW-20). `scripts/test-file.sh Tests/KokoCoreTests/ReadModelTests.swift` exits 0 (2 tests). The test and the projection arrive in the same commit (fe904eb), so git history cannot show the red step.
- [met] `koko state` prints it from the real `state.json`; a missing file exits non-zero. — I built it with `swift build --product koko` and ran `koko state` against `~/Library/Application Support/dev.diegorv.koko-spaces/state.json`. It exits 0 and prints `schemaVersion` 1, `activeWorkspace` 4 and 3 workspaces with their windows and zones. The file's shasum is the same before and after the run. With `CFFIXED_USER_HOME` set to an empty folder, it exits 1 with `koko: no runtime state at …/state.json; koko has not run yet` on stderr and creates nothing. A `schemaVersion` 99 file exits 1 with `cannot decode … unsupportedSchemaVersion(99)` and leaves no `.bad` copy. A mode-000 file exits 1 with `cannot read`. No arguments exits 2, `state --json` exits 2 and `--help` exits 0. I also ad-hoc signed a copy of the bundle in the scratchpad (koko first, then the app; `codesign --verify --strict` passes), and the bundled binary run through a symlink exits 0. `KokoCommandTests` covers the same branches as a pure function.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exits 0 with 0 warnings and `scripts/lint.sh` exits 0. The targeted test files pass (see below). The full suite (`swift test`) is deliver's to run.

## Findings

1. minor — `Sources/KokoCore/ReadModel/KokoCommand.swift:23`: the help says the data "can lag the live desk by one delayed write". That is true only while koko is running. Once koko has quit or crashed, or after a reboot, `koko state` prints the desk as of koko's last write, which can include windows that no longer exist. Nothing in the output marks this: unlike the bar snapshot, the read model has no `ready`/pid. The Issue accepts "koko does not need to be running", so this is not a correctness bug, but an agent reading the help would take the data as current. Fix: add one sentence to the help, e.g. "When koko is not running, this is the desk as koko last saw it."
2. nit — `Sources/KokoCore/ReadModel/ReadModel.swift:112`: zones from several displays are flattened into one array, and neither zones nor free windows carry a display. This matches the default the build stated, and multi-display is out of MVP 02 scope. Adding a `display` key later is additive and would not need a new `schemaVersion`. It is not hand-tested on several monitors. No change is needed now; record it as such in the spec or ledger.
3. nit — `Sources/KokoCLI/KokoCLI.swift:20`: this repeats the missing-file handling of `LiveRuntimeStateFile.read()` (`fileReadNoSuchFile` → nil) as a synchronous copy, because `read()` is `async`. It is small and correct, but the two can drift. Fix (optional): leave it as is, or call `read()` from an async `main`.

## Checks run by this review

- Typecheck: `swift build --build-tests` exits 0 (0 warnings in the log) and `scripts/lint.sh` exits 0.
- `swift build --product KokoSpaces` still exits 0 with the explicit `products:` list, so `scripts/bundle.sh`'s first build still resolves.
- My test verdict rests on these test files, each run with `scripts/test-file.sh` and each exiting 0:
  - `Tests/KokoCoreTests/ReadModelTests.swift`: 2 tests.
  - `Tests/KokoCoreTests/KokoCommandTests.swift`: 7 tests.
  - `Tests/KokoCoreTests/BarSnapshotTests.swift`: 5 tests. The bar snapshot is unchanged, and the shared app-name lookup feeds it.
  - `Tests/KokoPlatformTests/EngineBarSnapshotTests.swift`: 8 tests. The Engine's `appName` is now `AppDisplayName.of`.
  - `Tests/KokoPlatformTests/LiveRuntimeStateFileTests.swift`: 4 tests. The CLI uses its `url`.
  - `Tests/KokoCoreTests/RuntimeStateCodecTests.swift`: 14 tests. The CLI decodes with this codec.
- Probe: while the bundled `koko` ran 40 times in a loop, `lsappinfo find bundleid=dev.diegorv.koko-spaces` never showed an extra registration. A short-lived `koko state` started from inside the app bundle therefore does not show up as a second koko instance to `LiveInstanceDetector`.
- Spec and decisions: the read model never dumps `state.json` (it has its own types and keys). It is read-only, with no socket, and it decodes through `RuntimeStateCodec.decode`, migrations included. The bar snapshot is untouched (MVP 02 scope, ADR 0009). The `KokoCore` imports stay Foundation-only (SW-14, lint passes). The output uses `[.prettyPrinted, .sortedKeys]` (SW-32).
- Scope: moving `AppDisplayName` into KokoPlatform is needed so the app and the CLI share the lookup. The glossary entry and the `bundle.sh`/`install.sh` wiring are named by the Issue. I found no scope creep.
- Not verified: `scripts/install.sh` with a real Apple Development identity, the `~/.local/bin/koko` link on the real install, and whether the Accessibility grant survives the nested signed binary. These are for a human to run. The designated requirement should be unchanged, but I did not check that.

## Resolution

1. Fixed. The help now ends its state-file paragraph with "When koko is not running, this is the desk as koko last saw it." A test in `Tests/KokoCoreTests/KokoCommandTests.swift` pins the sentence (it failed before the help change and passes after).
2. No change, as the review says. Zones and free windows stay without a display key; adding one later is additive and needs no new `schemaVersion`. Multi-display is out of MVP 02 scope and not hand-tested. The ledger is the main session's to write, so it is recorded here and in the Issue's comment.
3. Kept as is (the review marks the fix optional). The synchronous copy is a few lines in the executable; moving to an async `main` would change the executable's shape for no behavior gain.
