"""Prints the displays and workspaces, and fails if a parked window shows on any
display. Run it after each physical step: unplug, plug, close or open the lid."""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kk

p = kk.probe()
for s in p["screens"]:
    print(f"display {'(main) ' if s['main'] else ''}{s['name']} origin=({s['x']},{s['y']}) {s['w']}x{s['h']}")
active = kk.active_number()
apps = kk.apps_by_number()
print("active:", active, "| workspaces:", apps)
parked = {a for n, names in apps.items() if n != active for a in names}
for app in sorted(parked | set(apps.get(active, []))):
    for w in kk.app_windows(app, p):
        if not w["onscreen"]:
            continue
        shows = {k: v for k, v in kk.visible_on(w, p).items() if v and v[0] > 2 and v[1] > 2}
        print(f"  {app:12s} {'parked' if app in parked else 'shown':6s} frame=({w['x']},{w['y']},{w['w']},{w['h']}) shows on {shows or 'nothing'}")
        if app in parked:
            kk.check(not shows, f"parked {app} stays out of sight")
kk.finish()
