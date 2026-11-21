# 13: Focus border and bar inset in Settings

**What to build:** The Settings window gets the focus border's colour and width and the bar's top inset. Border changes apply at once; the inset applies after a relaunch, and the window says so next to the field. Values are saved to `settings.json`.

**Blocked by:** 12

**Status:** ready-for-agent

**Notes:**

- The focus border today is built once at launch, and only when a colour is set; "no colour, no border". A live change must create, update or remove the border service while koko runs. Keep "no colour" as a way to turn the border off.
- A live inset change would recompute every display's visible frame, every zone and re-fit zoned windows; the owner chose relaunch instead.
- Width has a sensible range (the existing settings parser clamps it); the field enforces the same range.

- [ ] Test first (SW-20): updating border settings yields the new border model; clearing the colour removes it.
- [ ] Manual check after install: change colour and width and see the border change at once; change the inset, relaunch, see the bar gap change.
- [ ] The typecheck check and the full suite pass.
