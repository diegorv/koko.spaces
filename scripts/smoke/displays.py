"""Moves windows between the MacBook and the second display and checks that
each one joins the workspace the display it lands on shows (MVP 03 Issue 06).
Puts the displays in arrangement A (the MacBook main, the second display
above it at (-242,-1080)) and in arrangement B (the second display main, the
MacBook below it at (242,1080)) with displayplacer, and restores A at the
end, whatever happens.

In A: a TextEdit window moved onto the second display by Accessibility, and
another dragged there by its title bar, join its workspace, and a switch on
the MacBook leaves both in place. In B: a window dragged from the MacBook
onto the second display joins its (the main display's) workspace, and a
window moved from the second display onto the MacBook joins the MacBook's
workspace and stays there through a switch on the main display.

Every switch acts on the main display, and every displayplacer change hides
the second display's workspace and parks its windows (until MVP 03 Issues 07
and 09), so each arrangement opens its own windows after its change. Needs
exactly two displays, one of them the MacBook's, and two workspaces the main
display can switch to (scripts/smoke.sh setup leaves them)."""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kk
import re, subprocess

TEXT = "koko displays"

listing = subprocess.run(["displayplacer", "list"], capture_output=True, text=True).stdout
specs = re.findall(r'"(id:[^"]+)"', listing.strip().splitlines()[-1])
if len(specs) != 2:
    print("needs exactly two displays"); raise SystemExit(2)
# One block of `displayplacer list` per screen, each with its persistent id and type.
built_in = {m.group(1) for block in listing.split("\n\n") if "Type: MacBook built in screen" in block
            for m in [re.search(r"Persistent screen id: (\S+)", block)] if m}
macbook_spec = next((s for s in specs if re.match(r"id:(\S+)", s).group(1) in built_in), None)
if macbook_spec is None:
    print("needs the MacBook's built-in display"); raise SystemExit(2)
other_spec = next(s for s in specs if s is not macbook_spec)


def place(macbook_origin, other_origin):
    def at(spec, origin):
        return re.sub(r"origin:\([^)]*\)", f"origin:({origin[0]},{origin[1]})", spec)
    subprocess.run(["displayplacer", at(macbook_spec, macbook_origin), at(other_spec, other_origin)],
                   capture_output=True)
    kk.sleep(5)


def displays():
    """(the MacBook's screen, the other screen), as kk.screens() gives them."""
    screens = kk.screens()
    macbook = next(s for s in screens if "Built-in" in s["name"])
    return macbook, next(s for s in screens if s is not macbook)


def text_edit_ids():
    return {w["id"] for w in kk.app_windows("TextEdit")}


def open_window(screen):
    """Opens a TextEdit window, moves it onto `screen` by Accessibility and
    returns its CoreGraphics id, or None when none appeared."""
    before = text_edit_ids()
    kk.activate("TextEdit")
    kk.osa(f'tell application "TextEdit" to make new document with properties {{text:"{TEXT}"}}')
    kk.sleep(2)
    kk.move_window("TextEdit", screen["x"] + 100, screen["y"] + 120)
    kk.sleep(3)
    new = text_edit_ids() - before
    return next(iter(new), None)


def window(window_id):
    return next((w for w in kk.app_windows("TextEdit") if w["id"] == window_id), None)


def check_in(window_id, screen, label):
    """Checks that the window is shown, centred on `screen` and a member of
    the workspace koko shows there."""
    w = window(window_id)
    on = (kk.screen_of(w) or {}).get("key") if w else None
    shown = kk.shown_on(screen["key"]) if screen["key"] else None
    member = kk.workspace_of(window_id)
    kk.check(w is not None and w["onscreen"] and on == screen["key"] and shown is not None and member == shown,
             f"{label}: on {screen['name']}, in workspace {member}, which {screen['name']} shows ({shown})")


def drag_title_bar(window_id, screen):
    w = window(window_id)
    if w is None:
        return
    kk.drag(w["x"] + w["w"] / 2, w["y"] + 12, screen["x"] + screen["w"] / 2, screen["y"] + screen["h"] / 2)
    kk.sleep(3)


def switch_on_main_and_back(label, window_ids, screen):
    """Switches the main display to another workspace and back, checking
    after the first switch that each window stays where it is."""
    main = next(s for s in kk.screens() if s["isMain"])
    current = kk.shown_on(main["key"])
    target = next((n for n in kk.main_numbers() if n != current), None)
    kk.check(target is not None, f"{label}: another workspace for the main display: {kk.main_numbers()}")
    if target is None:
        return
    kk.switch_and_wait(target)
    for window_id in window_ids:
        check_in(window_id, screen, f"{label}, after a switch on {main['name']}")
    kk.switch_and_wait(current)


try:
    place((0, 0), (-242, -1080))
    macbook, other = displays()
    kk.check(macbook["isMain"], f"arrangement A: {macbook['name']} is main")
    moved = open_window(macbook)
    kk.check(moved is not None, "A: a TextEdit window opened")
    if moved is not None:
        check_in(moved, macbook, "A: the new window")
        kk.move_window("TextEdit", other["x"] + 200, other["y"] + 150)
        kk.sleep(3)
        check_in(moved, other, "A: moved by Accessibility")
    dragged = open_window(macbook)
    kk.check(dragged is not None, "A: a second TextEdit window opened")
    if dragged is not None:
        check_in(dragged, macbook, "A: the second window")
        drag_title_bar(dragged, other)
        check_in(dragged, other, "A: dragged by its title bar")
    switch_on_main_and_back("A", [w for w in (moved, dragged) if w is not None], other)

    place((242, 1080), (0, 0))
    macbook, other = displays()
    kk.check(other["isMain"], f"arrangement B: {other['name']} is main")
    dragged = open_window(macbook)
    kk.check(dragged is not None, "B: a TextEdit window opened")
    if dragged is not None:
        check_in(dragged, macbook, "B: the new window")
        drag_title_bar(dragged, other)
        check_in(dragged, other, "B: dragged onto the main display")
    moved = open_window(other)
    kk.check(moved is not None, "B: a second TextEdit window opened")
    if moved is not None:
        check_in(moved, other, "B: the second window")
        kk.move_window("TextEdit", macbook["x"] + 150, macbook["y"] + 150)
        kk.sleep(3)
        check_in(moved, macbook, "B: moved onto the MacBook by Accessibility")
        switch_on_main_and_back("B", [moved], macbook)
finally:
    place((0, 0), (-242, -1080))
    # TextEdit refuses `every document whose text is …` (error -1700), so
    # each document is compared in a loop.
    kk.osa('tell application "TextEdit"',
           'repeat with d in (get every document)',
           f'if (text of d as text) is "{TEXT}" then close d saving no',
           'end repeat',
           'end tell')
kk.finish()
