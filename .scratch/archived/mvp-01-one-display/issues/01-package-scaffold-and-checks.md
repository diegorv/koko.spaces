# 01: Package scaffold, ported zone geometry, checks and signed install

**What to build:** the empty repository becomes one SwiftPM package that builds, tests, lints and installs koko.spaces as a signed menu-bar app showing only its glyph, "koko.spaces" and Quit. The package already holds real code and real tests: Plonk's zone geometry and its tests, ported. After this Issue every relay-lite check passes in a fresh worktree.

**Blocked by:** none

**Status:** resolved

**Notes:**

- **Package** (ADR-0006). No Xcode project, no third-party dependency. Tools version 6.2, macOS 26. Targets:
  - `KokoCore`: pure library (Foundation and CoreGraphics value types only).
  - `CKokoPrivate`: a C target whose public header declares `_AXUIElementGetWindow`, as AeroSpace does (ADR-0004). SwiftPM needs one empty C file beside the header.
  - `KokoPlatform`: library, depends on `KokoCore` and `CKokoPrivate`.
  - `KokoSpaces`: the executable, depends on both libraries, with default main-actor isolation (SW-2).
  - `KokoCoreTests` and `KokoPlatformTests`.

  Swift 6 language mode with `NonisolatedNonsendingByDefault` on every target and zero warnings (SW-1). Do not turn on strict memory safety.
- **Zone geometry copied from Plonk** (ADR-0008, SW-44), from Plonk's original tree, the one that still has its tests:
  - the clamping helper;
  - the fraction rectangle, without its HTTP body parser;
  - the zone rectangle, without the dictionary initializer and dictionary output, and without zone names: the name field and the name-cleaning, refused-name, name-lookup and duplicate-name helpers go, since koko has no zone names;
  - the zone geometry functions;
  - the built-in templates as an ordered list: Full, Halves, Thirds, 60 / 40, 40 / 60, Quarters, Priority. Full and 40 / 60 are new. Halves is the default;
  - the frame-to-fraction conversion.

  Rename into glossary words while copying ("zone set" becomes "zone layout", "built-in zone sets" become "built-in templates"; SW-25). Rewrite force unwraps (SW-38). Rewrite or drop comments about MCP, agents, voice, HTTP or Plonk features. Each copied file starts with a one-line comment naming its source.
- **Ported tests** (Swift Testing only, SW-19): zone geometry, the built-in templates tile the display (as `@Test(arguments:)` over the templates, one failure per template, SW-20), zone gaps, the fraction round trip, and the zone rectangle tests that do not involve names. Plonk's zone layout editing tests (split, adjust, remove and heal) are not ported: that logic arrives with the MVP 04 editor. Keep Plonk's sentence-style names. Each file declares exactly one top-level type named after the file and ending in `Tests` (SW-42).
- **Coordinate flip** in `KokoPlatform`: Plonk's conversion between AppKit's bottom-left space and the core's top-left global space, made pure by taking the main display's height as a parameter (SW-41). It has small unit tests (a round trip, and a point on a display above the main one), so the platform test target is not empty.
- **App stub**: a SwiftUI app with a `MenuBarExtra` in `.menu` style (SW-17) showing a template glyph, "koko.spaces" and Quit. `LSUIElement` keeps it out of the Dock (story 90). Logging goes through one `Logger` subsystem, `dev.diegorv.koko-spaces`, with one category per area (SW-28, story 98).
- **Format and lint** (SW-31, story 95): a checked-in swift-format configuration (4-space indent, 120 columns, existing line breaks respected) and a format script that rewrites in place. The lint script runs `swift format lint --strict` over sources and tests. It also fails, naming the file, when any `KokoCore` source imports AppKit, SwiftUI, Cocoa, Carbon, ApplicationServices or ServiceManagement (SW-14). Run the formatter once so the lint starts clean.
- **One-file test script** (story 94). Given a test file path, it derives the module from the folder under the tests folder and the suite from the file name. If the file declares no top-level type of that name, it exits non-zero with a message. Otherwise it `exec`s `swift test` filtered to that suite, so its exit status is `swift test`'s (SW-42).
- **Bundle script**: a release build, then it assembles the `.app` in the build folder from a checked-in Info.plist template. Keys: bundle id `dev.diegorv.koko-spaces`, executable `KokoSpaces`, display name `koko.spaces`, `LSUIElement` true, minimum system 26.0. Not sandboxed, no entitlements. The result is unsigned.
- **Install script** (stories 1 to 4). It is run by a human only, never by an agent or a check. It:
  1. runs the bundle script;
  2. picks the signing identity: `KOKO_SIGN_IDENTITY` if set, otherwise the first valid "Apple Development" identity in the keychain;
  3. stops with an error when there is none, and never signs ad hoc;
  4. signs the bundle;
  5. compares the designated requirement with the copy installed now and warns "signing identity changed; macOS will ask for Accessibility again" when they differ;
  6. quits the running copy, replaces the app in the user's own Applications folder (in the home folder, created if missing, no sudo) and relaunches it.

  No names, team ids or certificate hashes are committed.
- **Licences** (ADR-0008): koko's own licence, `LICENSE` at the root, is MIT with the repository owner's copyright line. A third-party notices file lists Plonk (Copyright (c) 2026 ostapondo) and AeroSpace (Copyright (c) 2023 Nikita Bobko), each with the full MIT text.
- **Ignore file**: build folders, the assembled app, `.DS_Store`, signing keys.
- **relay-lite checks**: these names are relay-lite's contract, so they are spelled out here. Set the `checks` in `.agent-relay-lite/config.json` to exactly these values. If the main session already committed them so that relay-lite could launch this Issue, keep them as they are.
  - `setup`: `swift package resolve`
  - `typecheck`: `swift build --build-tests && scripts/lint.sh`
  - `testFile`: `scripts/test-file.sh <file>`
  - `suite`: `swift test`

  Also set `docs` to the glossary, the Swift guidelines, the ADR folder and the open-questions decision record (`GLOSSARY.md`, `docs/swift.md`, `docs/adr`, `docs/decisions/open-questions.md`). Leave every other key as it is.

**User stories:** 1, 2, 3, 4, 90, 91, 92, 93, 94, 95, 96, 98.
**Glossary:** zone, zone layout, template, display, main display.
**Rules:** SW-1, SW-2, SW-14, SW-17, SW-19, SW-20, SW-25, SW-28, SW-31, SW-38, SW-41, SW-42, SW-44; ADR-0004, ADR-0006, ADR-0008.

- [x] `swift build --build-tests` succeeds with zero warnings. The manifest sets Swift 6 mode and `NonisolatedNonsendingByDefault` on every target, default main-actor isolation on the app target only, and has no dependencies.
- [x] `swift test` runs the ported Plonk suites and the coordinate-flip suite with Swift Testing only, all passing. The build report gives the case count and names every Plonk test left out of the listed suites, each of which must involve zone names, a removed parser or zone layout editing.
- [x] The built-in templates are an ordered list starting Full, Halves, Thirds, 60 / 40, 40 / 60, Quarters, Priority, and the tiling test runs once per template.
- [x] No zone-name field or name helper is left in the ported code or tests, and no force unwrap remains in the copied geometry.
- [x] Every test file declares exactly one top-level type named after the file and ending in `Tests`. Every copied source file starts with a source comment.
- [x] `LICENSE` at the root holds the MIT licence text with the repository owner's copyright line. The third-party notices file has Plonk's and AeroSpace's copyright lines and MIT texts.
- [x] The one-file test script, run on one ported test file, runs only that suite (its case count is in the build report). Run on a temporary copy whose file name does not match its type, it exits non-zero without running tests. The copy is deleted afterwards.
- [x] The lint script passes on the tree. Temporarily adding `import AppKit` to a `KokoCore` file makes it fail with a message naming that file (shown in the build report, then reverted).
- [x] The bundle script produces an unsigned app whose Info.plist, read with `plutil`, has bundle id `dev.diegorv.koko-spaces`, executable `KokoSpaces`, `LSUIElement` true and minimum system 26.0. `sh -n` passes on every script. The install script is not run.
- [x] Reading the install script shows: the identity comes from `KOKO_SIGN_IDENTITY` or the first Apple Development identity; it exits with an error when none is found, with no ad-hoc fallback; it compares the designated requirement and warns; no identity name, team id or hash is committed.
- [x] Reading the app target shows a `MenuBarExtra` in `.menu` style with a template glyph, a "koko.spaces" row and Quit, and nothing else. Every `Logger` uses the subsystem `dev.diegorv.koko-spaces`, and a search of the sources finds no `print(` or `NSLog`.
- [x] After the bundle script runs, `git status --porcelain` lists nothing: the ignore file covers the build folders and the assembled app, and it also lists `.DS_Store` and signing key files.
- [x] `.agent-relay-lite/config.json` has exactly the four `checks` values above and the four `docs` paths, and each check command succeeds when run once from the worktree root.
- [x] The typecheck check and the full suite pass.

## Comments

- Licence: koko.spaces is MIT, with the repository owner's copyright line.
- Bootstrap: relay-lite refuses to launch any Issue while `checks.suite` is empty, so the main session commits the four `checks` values to `base` before launching this Issue. They only work once this Issue lands, which is expected. The main session also publishes the open-questions decision record at `docs/decisions/open-questions.md` with the other docs.
- 2026-11-17, branch `issue/01-package-scaffold-and-checks`: Swift package scaffold (KokoCore, KokoPlatform, app target), ported Plonk zone geometry and tests, coordinate-flip suite, lint/test-file/bundle/install scripts, LICENSE and third-party notices. Review fixes: bundle.sh strips the linker ad-hoc signature, install.sh finds the running copy by installed path, test-file.sh requires the `Tests` suffix, the template-order test is renamed. Full suite (`swift test`) at 0b8ba39 passed: 30 tests in 5 suites (KokoCoreTests) and 3 tests in 1 suite (KokoPlatformTests). Reviews: round 1 APPROVED (with nits, fixed), round 2 APPROVED.
