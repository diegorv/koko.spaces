# Issue 01 discovery: Connected displays on the Displays page

## Files that change

- `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift`: new `ConnectedDisplayItem` (name, slot, isMain, uuid?), `connectedDisplays` rows and `connectedDisplaysFooter`; the init's `connectedDisplays:` (`:210`) takes `[Display]` instead of `[DisplayID]` (the hint at `:242` keeps counting them); slots from `SlotRule.slots(of:rules:)` with the active profile's rules (`:243`), as `WorkspaceState.slots` computes them; strings `connectedDisplaysTitle`, `mainDisplayTitle`, `copyUUIDTitle`.
- `Sources/KokoSpaces/SettingsWindowView.swift:36`: pass `engine.state.displaysInReadingOrder` (Display values, which carry the live `name` and `isBuiltIn`); `:94-96`: a `connectedDisplaysSection` first on the page, a copy button (NSPasteboard) on rows with a UUID.
- `Tests/KokoCoreTests/SettingsWindowModelTests.swift`: three new tests; the one-display hint test (`:242`) passes `Display` values.
- `docs/spec/menu-bar-and-login.md:102` (Settings window paragraph and evidence), `docs/manual-checks.md` (new check 12).

## Plan

1. Tests first (red), then the model, then the view, then docs.
2. Row name: `Display.name`, else the display key (as the HUD's messages fall back, e.g. `WorkspaceState+MoveWorkspace.swift:61`).
3. Slot: `built-in` for `isBuiltIn`, the rule's slot, else `SlotRule.unclassified` (as `ReadModel.swift:358`).
4. UUID: `id.uuid` on every non-built-in row (classified or not), nil on the built-in panel.
5. Footer: `noActiveProfileTitle` while no profile is active, else nil.
6. Live updates: the view already reads `engine.state` (Observable), so a display change redraws the rows; checked by hand (manual check 12).

## Prior art

- `the displays page lists the active profile's slot rules in order, and says when none is active` (same file) for the active / none pair; `Fixtures.arrangementA`/`arrangementB` and `Fixtures.launchedState(displays:)` for the reading order.

## Risks and defaults taken

- **Criterion 1 names fixture A but calls the AW2724HF main.** In `Fixtures.arrangementA` the MacBook is main (and first in reading order); the AW2724HF is main in arrangement B. The behaviour is the same under either reading (each row's `isMain` is the display's). Default: the test runs on both arrangements (`@Test(arguments:)`), so A gives the MacBook main and first, B gives the AW2724HF as `externo 01`, main and first. Flagged for review.
- Fixtures carry no `name` or `isBuiltIn`; the tests set `name: "AW2724HF"`, `"Built-in Retina Display"` and `isBuiltIn` on copies.
- The slot rule matches by name (`nameContains: "AW2724HF"`).
