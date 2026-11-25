# Issue 02 discovery

Builds on Issue 01's package (work/01). Every file below is new unless a line is given.

## Files
- `Sources/KokoCore/Workspace/`: `WorkspaceState` (+ `+Handle`, `+Invariants`), `Workspace`, `WorkspaceID`, `Desk`, `DeskView`, `Member`, `MemberID`, `BundleID`, `Fingerprint`, `ClosedAppPolicy`, `Arrangement`, `Placement`, `TrackedWindow`, `WindowKey`, `LiveBinding`, `Visibility`, `IDCounters`, `DragState`, `BootSessionID`, `Frame`, `Invariant`, `InvariantViolation`.
- `Sources/KokoCore/Zones/`: `Zone`, `ZoneID`, `ZoneLayout` (copies a `Template`, minting zone ids).
- `Sources/KokoCore/Displays/`: `Display`, `DisplayID` (pure `identify` from UUID + frame), `DisplayConfigurationID`.
- `Sources/KokoCore/Events/`: `Event` (`launched` only), `Effect` (no case yet), `Observation` (displays only).
- `Sources/KokoCore/StatusMenu/StatusMenuModel.swift`.
- `Sources/KokoPlatform/Displays/`: `DisplayProvider`, `LiveDisplayProvider` (Plonk `ScreenIdentity.swift:9` `uuid(forIndex:)`, index keys dropped). `Sources/KokoPlatform/BootSession/BootSessionReader.swift` (`sysctl kern.boottime`). `Sources/KokoPlatform/Engine/Engine.swift`.
- `Sources/KokoSpaces/KokoSpacesApp.swift:6-27` becomes the composition root; `StatusMenu.swift`, `StatusMenuLabel.swift` render the model.
- `Package.swift:37-41`: `KokoPlatformTests` also depends on `KokoCore`.
- Tests: `KokoCoreTests/{FirstLaunchTests, DisplayIDTests, IdentifierCodingKeyTests, InvariantTests, RandomSequenceTests, StatusMenuModelTests}`, `Support/{SplitMix64, Fixtures}`; `KokoPlatformTests/EngineTests`, `Support/FakeDisplayProvider`.

## Plan (one commit per step, test first)
1. State types + `handle(.launched)`: first-launch test and template-copy test.
2. Display ids + configuration id + coding keys, with tests.
3. Invariant checker: one violating-state test per invariant plus a clean base; seeded random sequence (SplitMix64).
4. Status menu model with tests.
5. Platform: display provider (live + fake), boot session reader, Engine with its test.
6. App: composition root and menu rendered from the model.

## Prior art
Swift Testing style of `BuiltInTemplatesTests` (raw-identifier sentence names, inline literals). No earlier reducer tests exist.

## Defaults taken
- `desk.active` is optional: nil only before the first `launched`. Invariant 1 requires it set (the checker runs after events only).
- `launched` with a persisted state is treated as a first launch until Issue 09 reads the runtime state; the Engine always sends nil.
- `Effect` has no case yet (first launch moves nothing, no window is read), so the Engine's exhaustive switch is empty.
- Closed-app policy stored as `.showMissing` (UX-9 default); unused in MVP 01.
- Codable is left to Issue 09 (the Issue says so); the five key ids get `CodingKeyRepresentable` now. `DisplayID`'s key string is `<uuid>#<index>`; the configuration id joins the sorted keys with `,`.
- "Ordered by position" = by frame x, then y. A display with no UUID is skipped (no index fallback).
- Zone ids come from one counter in `IDCounters`; `Frame` is a koko struct (x, y, width, height) so Issue 09's JSON has plain objects.
- Label before launch is empty; rows are display-only toggles; the view takes the ⌃⌥⌘ digit from the row's number.

## Found while building
- The core's `Observation` type shadows the Observation module `@Observable` expands into, so `Engine.swift` uses scoped KokoCore imports and `launch()` lives in `Engine+Launch.swift`.
- Also added: `IdentifierCodingKey` (the key type the ids hand out) and `Support/RandomEvents` (the generator later Issues extend).

## Risks
- The bar label (glyph + text inside `MenuBarExtra`'s label) is not checked on screen here; it is a hand check.
- `NSScreen` read in the App initializer, before the run loop starts.
