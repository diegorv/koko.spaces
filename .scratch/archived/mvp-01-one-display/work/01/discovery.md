# Issue 01 discovery

Repo is docs only (no Swift yet), so every file below is new. Toolchain: Swift 6.4, `swift format` bundled.

## Files
- `Package.swift`: tools 6.2, `.macOS(.v26)`, Swift 6 mode, targets KokoCore, CKokoPrivate, KokoPlatform, KokoSpaces (+`defaultIsolation(MainActor.self)`), KokoCoreTests, KokoPlatformTests. `NonisolatedNonsendingByDefault` on every Swift target (a C target takes no Swift settings).
- `Sources/KokoCore/Zones/`: `Clamped.swift` (Plonk `Clamped.swift:1`), `FractionRect.swift` (`FracRect.swift:7`, `parse` dropped), `ZoneRect.swift` (`ZoneRect.swift:9`, name, `nameLimit`, `init?(dict:)`, `asDict`, `cleanName`, `isRefusedName`, custom decoder dropped), `ZoneGeometry.swift` (`Zones.swift:24`), `ZoneGeometry+Fraction.swift`, `BuiltInTemplates.swift` + `Template.swift` (`Zones.swift:8`, ordered list).
- `Sources/CKokoPrivate/include/CKokoPrivate.h` + `CKokoPrivate.c` (AeroSpace `Sources/PrivateApi/include/private.h:26`).
- `Sources/KokoPlatform/Coordinates/CoordinateFlip.swift` (Plonk `CGSpace.swift:8`, height as a parameter).
- `Sources/KokoSpaces/KokoSpacesApp.swift`: `MenuBarExtra` `.menu`, SF Symbol glyph, "koko.spaces" row, Quit; one `Logger`.
- `Tests/KokoCoreTests/`: `ZoneGeometryTests`, `BuiltInTemplatesTests`, `ZoneLayoutTests`, `ZoneGapTests`, `ZoneRectTests`. `Tests/KokoPlatformTests/CoordinateFlipTests`.
- `scripts/format.sh`, `lint.sh`, `test-file.sh`, `bundle.sh`, `install.sh`; `.swift-format`; `Bundle/Info.plist`; `.gitignore`; `LICENSE`; `THIRD_PARTY_NOTICES.md`.

## Plan (one commit per step)
1. Package, empty targets, ignore file, licences → `swift build --build-tests`.
2. Ported geometry test-first: tests copied from Plonk (`ZoneGeometryTests.swift`, `GrabMoveTests.swift:81` ZoneGapTests, `DeskMemoryTests.swift:113` round trip, `ZoneRectTests.swift:8`), plus a new order test for the templates; then the sources.
3. Coordinate flip + its tests. 4. App stub + Info.plist + bundle/install scripts. 5. swift-format config, format/lint/test-file scripts, run the formatter.

## Geometry kept / dropped
- Kept: `frame(for:in:gap:)`, `inset`, `union`, `neighbour`, `nearest`, `covered`, `overlaps`, `fraction(of:in:)`. `best!` in `neighbour`/`nearest` rewritten.
- Dropped as zone layout editing (MVP 04): `split`, `adjust`, `removeAndHeal`, and their helpers `snapValue`, `grid`, `minSide`, `magnet`, `stops` (editor divider dragging and keyboard steps). Dropped as names: `index(named:)`, `duplicateName`, `withoutDuplicateNames`.
- Tests left out: the 13 split/heal/snap/magnet tests of `ZoneGeometryTests`, the 7 `adjust` tests of `ZoneSetEditingTests`, and every `ZoneRectTests` test but `aZoneDecodesWithoutAName` (ported without its name assertion). `ZoneGapConfigTests` is about Plonk's `Config` (removed), not zone gaps.

## Defaults taken
- Names: `FracRect` → `FractionRect`, `BuiltinZoneSets` → `BuiltInTemplates` (`all: [Template]`, `defaultName = "Halves"`), `ZoneSetEditingTests` → `ZoneLayoutTests` (only spanning, neighbour and nearest remain). API is `package` (SW-26); tests use plain `import`.
- Bundle: `.build/koko.spaces.app`. Signing: hash of the first `Apple Development` line from `security find-identity -v -p codesigning`.
- `.agent-relay-lite/config.json`: checks already exact; `docs` already holds the four paths plus `docs/decisions/ux-decisions.md`, which the main session added. Left untouched (the Issue says leave other keys; removing a doc the main session listed is not asked).
- LICENSE copyright line: `Copyright (c) 2026 Diego R. v.` (git user name).

## Risks
- `swift format lint --strict` may flag raw-identifier test names; fix by config, not by dropping the style.
- Swift Testing `--filter` regex form needs checking for `test-file.sh`.
