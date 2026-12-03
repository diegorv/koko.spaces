VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|---|---|---|
| 1 | major | resolved | `DragLines.mouseUp` (`Sources/KokoPlatform/Engine/DragLines.swift:33-42`) settles a copy of `before` with `handle(.pointer(.dragged(location:frame:)))`. That is the same `follow(to:frame:)` the core's `.up` runs before `drop` (`WorkspaceState+Pointer.swift:38-41` vs `:21-23`), and `follow` changes only `drag` (`:228-255`). The armed line is read from `before.drag` to `settled.drag` and the drop line from `settled`. `Engine.logChanges` (`Engine.swift:563-567`) writes the armed line, then the drop line, then Issue 24's change lines. Tests: `a snap back into the window's own zone after the highlight changed on the up is a snap` and `a mouse-up that makes the move…`/`…the resize…` (`DragLinesTests.swift:226-251`) go through the real `handle`, and so does the Engine test `a drag that becomes a move only on its mouse-up writes the armed line and the drop line` (`EngineDispatchTests.swift:888`). Mutation I ran: replacing the settle with a no-op makes 3 tests fail (lines 236, 242, 249). I then restored the file from a copy, and the tree is clean. The spec bullet (`docs/spec/persistence-and-recovery.md:250`) and the discovery default now describe the up-only case. |
| 2 | minor | resolved | `DragLinesTests.swift:254-295` runs `WorkspaceState.handle(.pointer(.up…))` on built states for the free, divider-move, cross and `.error` branches, plus the click (`:253`). The settle mutation does not affect those branches, so they pass under it, as expected. They guard against a mismatch between what `DragLines` infers and what `drop` did. |

## Acceptance criteria

- [met] **One line each:** a move or resize drag writes one `drag … armed -> …` line and one `drop` line. A click with no drag writes neither. — On `.dragged`, `armed` fires only on the `.armed` -> `.moving`/`.resizing` change. On `.up`, it fires only when the up's own follow made that change, so the drag gets one armed line either way, plus one drop line. Wiring tests at `EngineDispatchTests.swift:851` (dragged path, click writes neither) and `:888` (up-only path, exactly 2 lines, armed first). `DragLinesTests` covers a click through the real `handle`, and it writes neither.
- [met] **Every outcome:** each `<outcome>` above is written for the drop that made it, with the window key from the drag's grab. — The drop now reads the drag as the core's follow leaves it, so the two failures from round 1 are fixed: the snap back into the own zone writes `snapped zone 4`, and an up-only move writes `snapped zone 3`. Each outcome has a hand-built test, and snap, free, dividers moved, crossed and `.error` also have a test through the core's own `.up`. The key comes from `grab.window`. Multi-display outcomes (`crossed`, a snap's `display`) were tested on built states only, never on two real displays.
- [met] **Cheap on drags:** `pointer .dragged` events compare only the case of `drag`, so a drag does not run Issue 24's full diff on every mouse move. — The `.dragged` branch of `Engine.swift:557-561` is unchanged: it calls `DragLines.armed` on the two drag cases and returns before `EventChangeLines.lines`. The extra settle `handle` runs only on `.up`, once per mouse-up.

## Findings

None open, none new.

## Checks run

- Typecheck: `swift build --build-tests && scripts/lint.sh` under `relay timeout 540`: exit 0. I ran it.
- Passed at this tree, relay record `scripts/test-file.sh Tests/KokoPlatformTests/DragLinesTests.swift` (cwd `.`, exit 0).
- Passed at this tree, relay record `scripts/test-file.sh Tests/KokoPlatformTests/EngineDispatchTests.swift` (cwd `.`, exit 0).
- Passed at this tree, relay record `bun test src/fixtures/fixtures.test.ts src/oracles/events.test.ts` (cwd `e2e`, exit 0).
- I cited 3 test files from records and ran none unmutated myself. I ran one mutation of `DragLinesTests.swift` with the settle removed: exit 1, 3 tests fail. The file was then restored byte for byte from a copy.
- The runner stopped no command at its bound.
- Scope: the fixes touch only `DragLines.swift`, `Engine.logChanges`, the two test files, the spec bullet and its evidence, and the workflow records. No core change.
- Not run: the full suite (the ship driver's), the e2e zones-01 and zones-02 lanes, and `bun run typecheck` (no e2e source changed since round 1, where it passed).
