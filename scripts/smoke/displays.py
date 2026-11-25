"""Moves windows between the MacBook and the second display and checks that
each one dragged there joins the workspace the display it lands on shows (MVP
03 Issue 06), and each one moved there by Accessibility is put back on its own
display, in its workspace (crossings-and-rules Issue 01).
Puts the displays in arrangement A (the MacBook main, the second display
above it at (-242,-1080)) and in arrangement B (the second display main, the
MacBook below it at (242,1080)) with displayplacer, and restores A at the
end, whatever happens.

In A: a VS Code window moved onto the second display by Accessibility is
put back on the MacBook, an iTerm window dragged there by its title bar joins
its workspace, and a switch on the MacBook leaves it in place. In B: a Chrome
window dragged from the MacBook onto the second display joins its (the main
display's) workspace, and an iTerm window moved from the second display onto
the MacBook by Accessibility is put back on the second display; dragged onto
the MacBook, it joins the MacBook's workspace and stays there through a
switch on the main display. The apps rotate so a quirk of one shows, and every label
names the app it drove.

In both, a click on the second display's bare desktop, then ⌃⌥⌘ and the
number of a hidden workspace, switches only the second display (MVP 03
Issue 09): the click changes no display's workspace, the MacBook's windows
keep their frames, and the second display's old windows show on no display.
When the owner's windows cover the second display, they move aside for the
click and back after (kk.aside_bare_point), and the label says so. The click
needs "Click wallpaper to reveal desktop" set to "Only in Stage Manager";
with "Always" it slides every window aside, so the check exits 2.

In both, ⌃⌥⌘⇧→ with a tracked window of the MacBook in front moves its
workspace to the second display (ADR-0014): the window keeps the keyboard
and shows on the second display, the second display's old workspace is
hidden, and the MacBook shows a hidden or new workspace, which the HUD names
(read by eye); ⌃⌥⌘B on the second display brings the hidden workspace back,
every window within 2 points of its frame before.

In both, ⌃⌥⌘⇧ and the number of the workspace the second display shows,
pressed with a window of the MacBook in front (Chrome in A, VS Code in B),
sends that window there: it shows on the second display, a member of its
workspace (MVP 03 Issue 10).

kk.switch acts on the main display, and each arrangement opens its own
windows after its change (kk.open_window); the check closes them at the end
and quits the apps it launched for them (kk.release), nothing else. Needs
exactly two displays, one of them the MacBook's, and two workspaces the main
display can switch to plus a hidden one (scripts/smoke.sh setup leaves
them)."""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kk
import re, subprocess

opened = []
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


def open_window(app, screen):
    """Opens a window of `app` (kk.open_window), moves it onto `screen` by
    Accessibility and returns its CoreGraphics id, or None when none appeared."""
    window_id = kk.open_window(app, "displays")
    if window_id is None:
        return None
    opened.append(window_id)
    kk.move_onto(window_id, screen)
    kk.sleep(3)
    return window_id


def check_in(window_id, screen, label):
    """Checks that the window is shown, centred on `screen` and a member of
    the workspace koko shows there."""
    w = kk.window(window_id)
    on = (kk.screen_of(w) or {}).get("key") if w else None
    shown = kk.shown_on(screen["key"]) if screen["key"] else None
    member = kk.workspace_of(window_id)
    kk.check(w is not None and w["onscreen"] and on == screen["key"] and shown is not None and member == shown,
             f"{label}: on {screen['name']}, in workspace {member}, which {screen['name']} shows ({shown})")


def drag_title_bar(window_id, screen):
    w = kk.window(window_id)
    if w is None:
        return
    kk.drag(w["x"] + w["w"] / 2, w["y"] + 12, screen["x"] + screen["w"] / 2, screen["y"] + screen["h"] / 2)
    kk.sleep(3)


def switch_on_main_and_back(label, windows, screen):
    """Switches the main display to another workspace and back, checking
    after the first switch that each window, an (app, id) pair, stays where
    it is."""
    main = next(s for s in kk.screens() if s["isMain"])
    current = kk.shown_on(main["key"])
    target = next((n for n in kk.main_numbers() if n != current), None)
    kk.check(target is not None, f"{label}: another workspace for the main display: {kk.main_numbers()}")
    if target is None:
        return
    kk.switch_and_wait(target)
    for app, window_id in windows:
        check_in(window_id, screen, f"{label}: the {app} window, after a switch on {main['name']}")
    kk.switch_and_wait(current)


def frames_on(screen, p=None):
    """The shown layer-0 windows centred on `screen`, by CoreGraphics id."""
    p = p or kk.probe()
    return {w["id"]: (w["x"], w["y"], w["w"], w["h"]) for w in p["windows"]
            if w["onscreen"] and w["layer"] == 0 and w["w"] > 80 and w["h"] > 80
            and (kk.screen_of(w, p) or {}).get("key") == screen["key"]}


def switch_only_the_other_display(label, macbook, other):
    """A click on `other`'s bare desktop, then ⌃⌥⌘ and the number of a
    hidden workspace, switches `other` alone; ⌃⌥⌘ and its old number then
    switches it back."""
    s = kk.state()
    shown_ids = set(s["desk"]["shown"].values())
    hidden = [w["number"] for w in s["workspaces"] if w.get("number") is not None and w["id"] not in shown_ids]
    old = kk.shown_on(other["key"])
    point, moved, undo = kk.aside_bare_point(other)
    kk.check(bool(hidden) and old is not None and point is not None,
             f"{label}: a hidden workspace {hidden}, {other['name']}'s number ({old}) and a bare point {point}{moved}")
    if not hidden or old is None or point is None:
        undo()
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
    undo()


def centred_on(window_id, screen, p):
    w = kk.window(window_id, p)
    return w is not None and w["onscreen"] and (kk.screen_of(w, p) or {}).get("key") == screen["key"]


def move_the_shown_workspace(label, macbook, other):
    """With a tracked window of `macbook`'s workspace focused, ⌃⌥⌘⇧→ moves
    that workspace to `other`: the window keeps the keyboard and shows on
    `other`, the workspace `other` showed is hidden, and `macbook` shows a
    workspace that was hidden or is new, which the HUD names. ⌃⌥⌘B on
    `other` then brings the hidden workspace back, each of its windows
    within 2 points of its frame before."""
    before = kk.state()["desk"]["shown"]
    mine, theirs = before.get(macbook["key"]), before.get(other["key"])
    p = kk.probe()
    tracked = kk.tracked_window_ids()
    theirs_frames = {i: f for i, f in frames_on(other, p).items() if i in tracked}
    front = next((i for i in sorted(frames_on(macbook, p)) if i in tracked and centred_on(i, macbook, p)), None)
    kk.check(mine is not None and theirs is not None and front is not None,
             f"{label}: a workspace on each display ({mine}, {theirs}) and a tracked window on {macbook['name']}")
    if mine is None or theirs is None or front is None or not kk.focus(front):
        return
    app = kk.focused().get("app")
    kk.key(124, kk.SHIFT_MODS)

    def moved_desk():
        shown = kk.state()["desk"]["shown"]
        return shown.get(other["key"]) == mine and shown.get(macbook["key"]) not in before.values()
    moved = kk.wait(moved_desk)
    kk.sleep(1)
    kk.check(moved, f"{label}: ⌃⌥⌘⇧→ moved workspace {mine} to {other['name']} and hid {theirs}")
    s = kk.state()
    filler = s["desk"]["shown"].get(macbook["key"])
    name = next((w["name"] for w in s["workspaces"] if w["id"] == filler), filler)
    print(f"  look: the HUD read \"{macbook['name']} now shows {name}\" (with \" (new)\" if it was created)")
    now = kk.focused()
    kk.check(now.get("app") == app and now.get("window") == front,
             f"{label}: {app}'s window {front} keeps the keyboard ({now})")
    p = kk.probe()
    kk.check(centred_on(front, other, p), f"{label}: {app}'s window {front} shows on {other['name']}")
    stray = [i for i in theirs_frames if centred_on(i, other, p) or centred_on(i, macbook, p)]
    kk.check(not stray, f"{label}: {other['name']}'s old windows are parked {stray or ''}")
    kk.key(11)
    back = kk.wait(lambda: kk.state()["desk"]["shown"].get(other["key"]) == theirs)
    kk.sleep(1)
    kk.check(back, f"{label}: ⌃⌥⌘B on {other['name']} brought workspace {theirs} back")
    p = kk.probe()
    off = [i for i, f in theirs_frames.items()
           if (now_frame := kk.frame(i, p)) is None or any(abs(a - b) > 2 for a, b in zip(now_frame, f))]
    kk.check(not off, f"{label}: each of its windows is back within 2 points of its frame {off or ''}")


def send_to_the_other_display(label, app, macbook, other):
    """Opens a window of `app` on `macbook` and sends it with ⌃⌥⌘⇧ and the
    number of the workspace `other` shows; it must then show on `other`."""
    number = kk.shown_on(other["key"])
    sent = open_window(app, macbook)
    kk.check(number is not None and sent is not None,
             f"{label}: {other['name']}'s number ({number}) and a {app} window on {macbook['name']}")
    if number is None or sent is None:
        return
    check_in(sent, macbook, f"{label}: the {app} window to send")
    if not kk.focus(sent):
        return
    kk.key(kk.DIGIT[number], kk.SHIFT_MODS)
    def arrived():
        w = kk.window(sent)
        return w is not None and (kk.screen_of(w) or {}).get("key") == other["key"]
    kk.wait(arrived)
    kk.sleep(1)
    check_in(sent, other, f"{label}: the {app} window sent with ⌃⌥⌘⇧{number}")


try:
    place((0, 0), (-242, -1080))
    macbook, other = displays()
    kk.check(macbook["isMain"], f"arrangement A: {macbook['name']} is main")
    moved = open_window("Visual Studio Code", macbook)
    if moved is not None:
        check_in(moved, macbook, "A: the new VS Code window")
        kk.move_onto(moved, other, 0.1)
        kk.sleep(3)
        check_in(moved, macbook, "A: the VS Code window moved by Accessibility, put back")
    dragged = open_window("iTerm", macbook)
    if dragged is not None:
        check_in(dragged, macbook, "A: the new iTerm window")
        drag_title_bar(dragged, other)
        check_in(dragged, other, "A: the iTerm window dragged by its title bar")
    if dragged is not None:
        switch_on_main_and_back("A", [("iTerm", dragged)], other)
    switch_only_the_other_display("A", macbook, other)
    move_the_shown_workspace("A", macbook, other)
    send_to_the_other_display("A", "Google Chrome", macbook, other)

    place((242, 1080), (0, 0))
    macbook, other = displays()
    kk.check(other["isMain"], f"arrangement B: {other['name']} is main")
    dragged = open_window("Google Chrome", macbook)
    if dragged is not None:
        check_in(dragged, macbook, "B: the new Chrome window")
        drag_title_bar(dragged, other)
        check_in(dragged, other, "B: the Chrome window dragged onto the main display")
    moved = open_window("iTerm", other)
    if moved is not None:
        check_in(moved, other, "B: the new iTerm window")
        kk.move_onto(moved, macbook, 0.1)
        kk.sleep(3)
        check_in(moved, other, "B: the iTerm window moved onto the MacBook by Accessibility, put back")
        drag_title_bar(moved, macbook)
        check_in(moved, macbook, "B: the iTerm window dragged onto the MacBook")
        switch_on_main_and_back("B", [("iTerm", moved)], macbook)
    switch_only_the_other_display("B", macbook, other)
    move_the_shown_workspace("B", macbook, other)
    send_to_the_other_display("B", "Visual Studio Code", macbook, other)
finally:
    place((0, 0), (-242, -1080))
    for app, exited in kk.release(opened)[1].items():
        kk.check(exited, f"quit {app} (launched by the check)")
kk.finish()
