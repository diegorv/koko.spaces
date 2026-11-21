VERDICT: APPROVED

## Acceptance criteria

- [met] Test first (SW-20): codec round trip; a missing file plus defaults values yields settings with those values; a missing file without defaults yields the built-in defaults; a corrupt file is moved to `.bad` and defaults are used. — Codec round trip: `Tests/KokoCoreTests/SettingsCodecTests.swift:16-25` (`@Test(arguments:)`, no colour, opaque, translucent with width and inset). Missing file plus defaults values: `Tests/KokoPlatformTests/LiveSettingsFileTests.swift:33-48` (settings equal the values, the written file decodes to them, the three keys were read) and the pure copy in `Tests/KokoCoreTests/UserSettingsTests.swift:14-24`. Missing file without defaults: `LiveSettingsFileTests.swift:50-57` and `UserSettingsTests.swift:8-12`. Corrupt file: `LiveSettingsFileTests.swift:74-90` (bytes kept in `settings.json.bad`, built-in settings returned and written, keys not read). Test names are raw-identifier sentences and tables use `@Test(arguments:)` (SW-20). The test-first order cannot be confirmed from history (tests and code share commits 051b3ca and 5cb4e19); the build report says the suites failed to compile first.
- [met] koko reads the border and the inset from the file; the defaults keys are not read again once the file exists. — `Sources/KokoSpaces/KokoSpacesApp.swift:39-51`: the three `CFPreferencesCopyAppValue` reads are gone, `LiveSettingsFile(bundleID:).load` supplies `focusBorderColor`/`focusBorderWidth` to `FocusBorder` and `barTopInset` to `LiveDisplayProvider`. The defaults closure is called only in the `fileReadNoSuchFile` branch (`Sources/KokoPlatform/Settings/LiveSettingsFile.swift:35-41`). Covered by `LiveSettingsFileTests.swift:59-72` (valid file, `keysRead.isEmpty`) and `:74-90` (corrupt file, `keysRead.isEmpty`). The parsing rules are unchanged: the copy goes through `FocusBorderSettings.color/width` and `BarTopInset.points`, and the colour is written back as `#RRGGBB` or `#RRGGBBAA`, which the same parser reads. The real launch is a manual SW-24 check and was not run.
- [met] ADR-0009 updated. — `docs/adr/0009-bar-bridge-before-the-cli.md:16`: the inset now lives in `settings.json` with the focus border's colour and width, the one-time copy of the three keys is described, and so is the consequence that a later `defaults write` has no effect.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 with no warnings; `scripts/lint.sh` exit 0; the targeted test files listed below all exit 0. The full suite (`swift test`) is deliver's to run.

## Findings

1. minor — `Sources/KokoPlatform/Settings/LiveSettingsFile.swift:55-64`: when moving the unreadable file aside fails, `setAside` still writes the built-in settings over `settings.json`, so the user's original bytes are gone and no `.bad` copy exists. Today that loses only three values, but Issues 09 and 11 put templates and hotkeys in this file. Fix: return the built-in settings without writing when the move throws, so the original stays on disk and the next launch tries again. Add a test, e.g. a pre-existing read-only `settings.json.bad` folder or another way to make the move fail, that checks the original bytes survive.
2. nit — `Sources/KokoSpaces/KokoSpacesApp.swift:41` / `LiveSettingsFile.swift:32`: `load` decodes and encodes JSON synchronously on the main actor, which departs from SW-45 (JSON coding is `@concurrent`). The deviation is justified and documented in the doc comment: the composition root's synchronous `init` needs the values, and the CFPreferences reads it replaces were synchronous too. No change needed unless the owner wants it recorded as an exception.
3. nit — no test covers the write-failure path (`LiveSettingsFile.swift:69-77`): `load` should still return the copied settings when the folder cannot be written, and the keys are copied again on the next launch. The build report lists this as untested. Fix (optional): a test with an unwritable folder that checks the returned settings.
4. nit — `docs/adr/0009-bar-bridge-before-the-cli.md:18` says the contract is shared with the dotfiles' `.scratch/sketchybar-v2b/spec.md`. If the dotfiles set `barTopInset` with `defaults write`, that stops working after this build's first launch. The same goes for the `focusBorderColor` that `scripts/smoke/zones.py:3` assumes. This repo cannot fix it; the owner should update the dotfiles spec and setup to edit `settings.json`.

## Checks run

- Typecheck: `swift build --build-tests` passed (exit 0, 0 warnings), and `scripts/lint.sh` passed (exit 0).
- The test verdict rests on these files, each run with `scripts/test-file.sh` and read from its own exit status. All passed:
  - `Tests/KokoCoreTests/SettingsCodecTests.swift`: 10 tests
  - `Tests/KokoCoreTests/UserSettingsTests.swift`: 3 tests
  - `Tests/KokoPlatformTests/LiveSettingsFileTests.swift`: 5 tests
  - `Tests/KokoCoreTests/FocusBorderSettingsTests.swift`: 3 tests
  - `Tests/KokoCoreTests/BarTopInsetTests.swift`: 1 test
  - `Tests/KokoCoreTests/FocusBorderModelTests.swift`: 7 tests
- The full suite was not run; that is deliver's job.
- Scope: every changed file traces to the Issue. That covers the new KokoCore settings types, the KokoPlatform file, the composition root, ADR-0009 and the two doc comments the change made stale. `docs/spec/` is not edited, which is correct: its README says the snapshot describes nothing from MVP 02 onward.
- Spec decisions: SW-32 (pretty, sorted keys, Application Support folder), SW-33 (`.atomic` write), SW-34 (`settings.json` next to `state.json`), SW-35 (`schemaVersion` read first, a pure `migrations` list tested with injected steps, `decodeIfPresent` for every field, `.bad` copy) and SW-28 (logger category `settings`, error text private) are all followed. The codec mirrors `RuntimeStateCodec` line for line.
- Not checked: a real launch (that the file is created from the owner's existing keys and the border and inset look the same). That is a manual check under SW-24.

## Resolution

1. Fixed. `setAside` returns the built-in settings without writing when removing the old `.bad` copy or the move throws, so `settings.json` keeps its bytes and the next launch tries again. Test: `a corrupt file that cannot be set aside is left as it is` (a read-only `settings.json.bad` folder holding a file makes the move fail; the original bytes survive).
2. No change, as the review says: the synchronous load is documented and needed by the composition root's synchronous `init`.
3. Fixed. Test: `with no file and a folder that cannot be written the copied settings are still returned` (read-only folder; the copied inset is returned and no file is written).
4. No change in this repo: the owner updates the dotfiles' sketchybar spec and setup, and `scripts/smoke/zones.py`'s assumption, to edit `settings.json` instead of `defaults write`.
