"""Moves the second display around the main one with displayplacer and checks,
for each arrangement, that no window koko's runtime state holds as parked
shows on either display. A hidden window parks at its own display's corner.
In each arrangement it then switches the second display alone to a hidden
workspace (kk.switch with its display key, MVP 03 Issue 09) and checks that
its windows park at its own corner, beside the corner's side edge and, for a
bottom corner, at most 64 points above its visible frame's bottom (macOS
leaves a bottom park tens of points higher; in arrangement A that is x past
the AW2724HF's right edge and y about -32), and are still there 10 s later.
Restores the starting arrangement at the end. Needs exactly two displays,
a window on the second display and a hidden workspace (setup leaves them)."""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kk
import re, subprocess

listing = subprocess.run(["displayplacer", "list"], capture_output=True, text=True).stdout
specs = re.findall(r'"(id:[^"]+)"', listing.strip().splitlines()[-1])
if len(specs) != 2:
    print("needs exactly two displays"); raise SystemExit(2)
main_spec = next(s for s in specs if "origin:(0,0)" in s)
other_spec = next(s for s in specs if s is not main_spec)
p = kk.probe()
main, other = kk.main_screen(p), next(s for s in p["screens"] if not s["main"])
mw, mh, ow, oh = main["w"], main["h"], other["w"], other["h"]
start = re.search(r"origin:\((-?\d+),(-?\d+)\)", other_spec).groups()
arrangements = [
    ("right, tops aligned", mw, 0), ("right, bottoms aligned", mw, mh - oh),
    ("below, left edges aligned", 0, mh), ("below, centred", (mw - ow) // 2, mh),
    ("left", -ow, 0), ("above, centred", (mw - ow) // 2, -oh),
]
if not kk.parked_window_ids():
    print("no parked window: run setup first"); raise SystemExit(2)


def corner(display, frames):
    """ParkingGeometry.corner: the first of bottom-right, bottom-left,
    top-right and top-left that no other display reaches."""
    x0, y0, x1, y1 = display
    def reached(c):
        for ox0, oy0, ox1, oy1 in (f for f in frames if f != display):
            beyond = ox1 > x1 if c.endswith("right") else ox0 < x0
            within = oy1 > y0 if c.startswith("bottom") else oy1 > y0 and oy0 < y1
            if beyond and within:
                return True
        return False
    return next((c for c in ("bottom-right", "bottom-left", "top-right", "top-left") if not reached(c)),
                "bottom-right")


def parked_at_corner(w, sc, frames):
    """Whether a probe window sits at the park point of `sc`'s corner."""
    frame, v = kk.rect(sc), kk.rect(sc["visible"])
    c = corner(frame, frames)
    side = v if c.startswith("bottom") else frame
    beside = w["x"] >= side[2] - 2 if c.endswith("right") else w["x"] + w["w"] <= side[0] + 2
    height = v[3] - 64 <= w["y"] <= v[3] if c.startswith("bottom") else abs(w["y"] - v[1]) <= 40
    return beside and height


def switch_the_second_display(name):
    """Switches the second display alone to a hidden workspace, checks that
    its windows park at its corner and stay there, then switches it back."""
    p = kk.probe()
    second = next(sc for sc in kk.screens(p) if not sc["isMain"])
    s = kk.state()
    shown_ids = set(s["desk"]["shown"].values())
    hidden = [w["number"] for w in s["workspaces"] if w.get("number") is not None and w["id"] not in shown_ids]
    old = kk.shown_on(second["key"]) if second["key"] else None
    tracked = kk.tracked_window_ids()
    windows = [w["id"] for w in p["windows"] if w["id"] in tracked and w["onscreen"] and w["layer"] == 0
               and (kk.screen_of(w, p) or {}).get("key") == second["key"]]
    owners = {w["id"]: w["owner"] for w in p["windows"]}
    kk.check(bool(hidden) and old is not None and bool(windows),
             f"{name}: a hidden workspace {hidden}, the second display's number ({old}) and its windows "
             f"{[f'{owners[i]} {i}' for i in windows]}")
    if not hidden or old is None or not windows:
        return
    kk.switch(hidden[0], display=second["key"])
    kk.check(kk.wait(lambda: kk.shown_on(second["key"]) == hidden[0]),
             f"{name}: the second display switched to {hidden[0]}")
    kk.sleep(1)
    for label, delay in (("parked", 0), ("still parked 10 s later", 10)):
        kk.sleep(delay)
        p = kk.probe()
        sc = next(x for x in p["screens"] if (x["x"], x["y"]) == (second["x"], second["y"]))
        frames = [kk.rect(x) for x in p["screens"]]
        placed = {w["id"]: w for w in p["windows"] if w["id"] in windows and w["layer"] == 0}
        off = [f"{owners[i]} {i} at ({placed[i]['x']},{placed[i]['y']})" if i in placed else f"{owners[i]} {i} gone"
               for i in windows if i not in placed or not parked_at_corner(placed[i], sc, frames)]
        kk.check(not off, f"{name}: the second display's windows {label} at its {corner(kk.rect(sc), frames)} {off or ''}")
    kk.switch(old, display=second["key"])
    kk.wait(lambda: kk.shown_on(second["key"]) == old)
    kk.sleep(1)


def place(x, y):
    subprocess.run(["displayplacer", main_spec, re.sub(r"origin:\([^)]*\)", f"origin:({x},{y})", other_spec)],
                   capture_output=True)
    kk.sleep(5)


for name, x, y in arrangements:
    place(x, y)
    p = kk.probe()
    parked = kk.parked_window_ids()
    shows = [f"{w['owner']} {v[0]}x{v[1]}" for w in p["windows"]
             if w["id"] in parked and w["onscreen"] and w["layer"] == 0
             for v in kk.visible_on(w, p).values() if v and v[0] > 2 and v[1] > 2]
    kk.check(not shows, f"{name}: no parked window shows on any display {shows or ''}")
    switch_the_second_display(name)
place(*start)
kk.finish()
