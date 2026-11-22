"""Moves the second display around the main one with displayplacer and checks,
for each arrangement, that no window koko's runtime state holds as parked
shows on either display. A hidden window parks at its own display's corner;
each move of the second display hides its workspace and parks its windows at
the main display's corner (until MVP 03 Issue 07), so the arrangements check
main-display parking. Restores the starting arrangement at the end. Needs
exactly two displays."""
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
place(*start)
kk.finish()
