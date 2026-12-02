# Third-party notices

koko.spaces contains code copied from the projects below (ADR-0008). Each copied file starts with a comment naming its source.

## Plonk

https://github.com/ostapondo/Plonk

Copied into koko.spaces:

- Zone geometry and built-in templates: `Sources/KokoCore/Zones/` (`BuiltInTemplates`, `Clamped`, `FractionRect`, `ZoneGeometry`, `ZoneGeometry+Fraction`, `ZoneRect`, and the minimum side and the divider magnet in `ZoneGeometry+Divider`), with the tests ported into `Tests/KokoCoreTests/` (`BuiltInTemplatesTests`, `ZoneGapTests`, `ZoneGeometryTests`, `ZoneLayoutTests`, `ZoneRectTests`).
- The coordinate flip: `Sources/KokoPlatform/Coordinates/CoordinateFlip.swift`.
- Display identity by UUID: `Sources/KokoPlatform/Displays/LiveDisplayProvider.swift`.
- The HUD, trimmed to text only: `Sources/KokoPlatform/HUD/LiveHUD.swift`.
- The Accessibility wrapper, trimmed to reading windows and extended with the CoreGraphics window id, the focused window and a position write: `Sources/KokoPlatform/Accessibility/AccessibilityElement.swift`.
- The CoreGraphics window-list reader and its frame match: `Sources/KokoPlatform/WindowSystem/WindowListReader.swift`, with the frame-match test ported into `Tests/KokoPlatformTests/WindowListReaderTests.swift`.
- The event tap, made main-actor, listen-only and mouse-only, with its port invalidated on teardown: `Sources/KokoPlatform/MouseTap/LiveMouseTap.swift`.
- The Carbon hotkey pattern, trimmed to one hotkey per registration, with a signature check: `Sources/KokoPlatform/Hotkeys/CarbonHotkeyRegistry.swift`.
- The zone overlay, trimmed to one click-through panel with a plain appearance struct and the six-colour zone palette (no config, no interactive picker, no zone names): `Sources/KokoPlatform/ZoneOverlay/ZoneOverlay.swift` and `Sources/KokoPlatform/ZoneOverlay/ZoneOverlayAppearance.swift`.
- `Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift` reuses the panel setup from koko.spaces’ copy of Plonk’s zone overlay to draw a single outline.

```
MIT License

Copyright (c) 2026 ostapondo

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## AeroSpace

https://github.com/nikitabobko/AeroSpace

Copied into koko.spaces:

- The private `_AXUIElementGetWindow` declaration: `Sources/CKokoPrivate/include/CKokoPrivate.h`.
- Window attributes transcribed as test data from its AX dumps (`axDumps/`): `Tests/KokoCoreTests/EligibilityTests.swift`.
- The per-app Accessibility thread with its own run loop and its cancellable async bridge, adapted: `Sources/KokoPlatform/Accessibility/AccessibilityWorker.swift`.
- The Accessibility observer subscription, with its split of notifications between the app element and each window element, adapted: `Sources/KokoPlatform/Accessibility/AccessibilityWatcher.swift`.
- The park-point offsets, with the Zoom exception: `Sources/KokoCore/Parking/ParkingGeometry.swift`.
- The frame-setting order (size, position, size), the enhanced-user-interface toggle around it, and the raise-then-activate focus, as pure step lists: `Sources/KokoPlatform/Accessibility/AccessibilityPlan.swift`.

```
MIT License

Copyright (c) 2023 Nikita Bobko

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```
