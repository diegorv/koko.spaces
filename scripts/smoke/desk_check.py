"""Prints each display with the workspace koko shows there and every window
koko tracks, and fails if a parked window shows on any display. A window is
parked when koko's runtime state says so, whatever workspace it is in. Run
it after each physical step: unplug, plug, close or open the lid."""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kk

p = kk.probe()
for s in kk.screens(p):
    shown = kk.shown_on(s["key"]) if s["key"] else None
    print(f"display {'(main) ' if s['isMain'] else ''}{s['name']} origin=({s['x']},{s['y']}) {s['w']}x{s['h']}"
          f" shows workspace {shown}")
print("active:", kk.active_number(), "| workspaces:", kk.apps_by_number())
parked = kk.parked_window_ids()
tracked = kk.tracked_window_ids()
for w in p["windows"]:
    if w["id"] not in tracked or not w["onscreen"] or w["layer"] != 0:
        continue
    is_parked = w["id"] in parked
    shows = {k: v for k, v in kk.visible_on(w, p).items() if v and v[0] > 2 and v[1] > 2}
    print(f"  {w['owner']:12s} {w['id']:>6} {'parked' if is_parked else 'shown':6s}"
          f" frame=({w['x']},{w['y']},{w['w']},{w['h']}) shows on {shows or 'nothing'}")
    if is_parked:
        kk.check(not shows, f"parked {w['owner']} window {w['id']} stays out of sight")
kk.finish()
