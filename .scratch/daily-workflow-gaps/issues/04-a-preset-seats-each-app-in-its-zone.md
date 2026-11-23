
- 2026-11-22, retest of (3) by the agent (same install, ws3 on the MacBook shown before every launch, TextEdit seated in zone 2 of ws3, three launch paths):
  - A file opened with TextEdit not running (`open -a TextEdit nota.txt`, as from Finder): the window opens in the zone, (883,87,586,803). Pass 2 of 2.
  - `open -a TextEdit` (as a Dock click), then ⌘N: TextEdit first shows its Open panel; koko puts that panel in the zone ((883,87,831,802)), and the document window ⌘N opens right after stays at (146,87,586,488) while `koko state` lists it in zone 6. Fail 3 of 3.
  - AppleScript `activate` + `make new document` with TextEdit not running: the Open panel flashes, then the document window stays at (146,87,586,488), listed in zone 6. Fail 3 of 3.
  - With TextEdit already running (no Open panel), a new document lands in the zone every time.
  - Reading: koko spends the seat's restore on TextEdit's transient Open panel; the document window that follows inherits the zone placement without being restored. The seat was removed with ⇧-drag after the retest.
