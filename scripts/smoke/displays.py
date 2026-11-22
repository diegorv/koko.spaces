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

In both, a click on the second display's bare desktop, then ⌃⌥⌘ and the
number of a hidden workspace, switches only the second display (MVP 03
Issue 09): the click changes no display's workspace, the MacBook's windows
keep their frames, and the second display's old windows show on no display.
The click needs "Click wallpaper to reveal desktop" set to "Only in Stage
Manager"; with "Always" it slides every window aside, so the check exits 2.

In both, ⌃⌥⌘⇧ and the number of the workspace the second display shows,
pressed with a TextEdit window of the MacBook in front, sends that window
there: it shows on the second display, a member of its workspace (MVP 03
Issue 10).

kk.switch acts on the main display, and each arrangement opens its own
windows after its change. Needs exactly two displays, one of them the
MacBook's, and two workspaces the main display can switch to plus a hidden
one (scripts/smoke.sh setup leaves them)."""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kk
import re, subprocess

TEXT = "koko displays"

listing = subprocess.run(["displayplacer", "list"], capture_output=True, text=True).stdout
specs = re.findall(r'"(id:[^"]+)"', listing.strip().splitlines()[-1])
if len(specs) != 2:
    print("needs exactly two displays"); raise SystemExit(2)
refusal = kk.pointer_check()
if refusal:
    print(refusal); raise SystemExit(2)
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


def frames_on(screen, p=None):
    """The shown layer-0 windows centred on `screen`, by CoreGraphics id."""
    p = p or kk.probe()
    return {w["id"]: (w["x"], w["y"], w["w"], w["h"]) for w in p["windows"]
            if w["onscreen"] and w["layer"] == 0 and w["w"] > 80 and w["h"] > 80
            and (kk.screen_of(w, p) or {}).get("key") == screen["key"]}


def bare_point(screen, p=None):
    """A point of `screen`'s visible frame that no shown window covers, or None."""
    p = p or kk.probe()
    sc = next(s for s in p["screens"] if (s["x"], s["y"]) == (screen["x"], screen["y"]))
    v = sc["visible"]
    windows = [kk.rect(w) for w in p["windows"] if w["onscreen"] and w["layer"] == 0]
    for fy in (0.9, 0.5, 0.1):
        for fx in (0.95, 0.05, 0.5, 0.75, 0.25):
            x, y = v["x"] + v["w"] * fx, v["y"] + v["h"] * fy
            if not any(r[0] <= x < r[2] and r[1] <= y < r[3] for r in windows):
                return x, y
    return None


def switch_only_the_other_display(label, macbook, other):
    """A click on `other`'s bare desktop, then ⌃⌥⌘ and the number of a
    hidden workspace, switches `other` alone; ⌃⌥⌘ and its old number then
    switches it back."""
    s = kk.state()
    shown_ids = set(s["desk"]["shown"].values())
    hidden = [w["number"] for w in s["workspaces"] if w.get("number") is not None and w["id"] not in shown_ids]
    old = kk.shown_on(other["key"])
    point = bare_point(other)
    kk.check(bool(hidden) and old is not None and point is not None,
             f"{label}: a hidden workspace {hidden}, {other['name']}'s number ({old}) and a bare point {point}")
    if not hidden or old is None or point is None:
        return
    target = hidden[0]
    p = kk.probe()
    macbook_frames = frames_on(macbook, p)
    old_windows = set(frames_on(other, p)) & kk.tracked_window_ids()
    before = kk.state()["desk"]["shown"]
    kk.click(*point)
    kk.sleep(1)
    kk.check(kk.state()["desk"]["shown"] == before, f"{label}: the click on {other['name']} switched nothing")
    kk.key(kk.DIGIT[target])
    switched = kk.wait(lambda: kk.shown_on(other["key"]) == target)
    kk.sleep(1)
    kk.check(switched, f"{label}: ⌃⌥⌘{target} switched {other['name']} to {target} ({kk.shown_on(other['key'])})")
    kk.check(kk.state()["desk"]["shown"].get(macbook["key"]) == before.get(macbook["key"]),
             f"{label}: {macbook['name']} still shows its workspace")
    p = kk.probe()
    now = frames_on(macbook, p)
    moved = [i for i, f in macbook_frames.items() if now.get(i) != f]
    kk.check(not moved, f"{label}: {macbook['name']}'s windows kept their frames {moved or ''}")
    shows = [w["id"] for w in p["windows"] if w["id"] in old_windows and w["onscreen"] and w["layer"] == 0
             for v in kk.visible_on(w, p).values() if v and v[0] > 2 and v[1] > 2]
    kk.check(not shows, f"{label}: {other['name']}'s old windows show on no display {shows or ''}")
    kk.key(kk.DIGIT[old])
    kk.wait(lambda: kk.shown_on(other["key"]) == old)
    kk.sleep(1)


def send_to_the_other_display(label, macbook, other):
    """Opens a TextEdit window on `macbook` and sends it with ⌃⌥⌘⇧ and the
    number of the workspace `other` shows; it must then show on `other`."""
    number = kk.shown_on(other["key"])
    sent = open_window(macbook)
    kk.check(number is not None and sent is not None,
             f"{label}: {other['name']}'s number ({number}) and a TextEdit window on {macbook['name']}")
    if number is None or sent is None:
        return
    check_in(sent, macbook, f"{label}: the window to send")
    kk.activate("TextEdit")
    kk.key(kk.DIGIT[number], kk.SHIFT_MODS)
    def arrived():
        w = window(sent)
        return w is not None and (kk.screen_of(w) or {}).get("key") == other["key"]
    kk.wait(arrived)
    kk.sleep(1)
    check_in(sent, other, f"{label}: sent with ⌃⌥⌘⇧{number}")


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
    switch_only_the_other_display("A", macbook, other)
    send_to_the_other_display("A", macbook, other)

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
    switch_only_the_other_display("B", macbook, other)
    send_to_the_other_display("B", macbook, other)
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
