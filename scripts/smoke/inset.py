"""Checks the bar's top inset on every display: barTopInset from
settings.json (0 when absent) is taken off the top of each display's visible
frame, so a window snapped into a zone there has its top at that display's
visible frame top plus the inset, plus the zone's own offset. Snaps setup's
doc window (kk.role, a Terminal window) into the left half of each display,
the main display last, where it ends in HOME as setup left it. Needs a
two-zone layout such as Halves in the workspace every display shows. Every
label names the app it drove."""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kk

DOC_APP, DOC = kk.role("doc")
inset = float(kk.settings().get("barTopInset", 0))
print(f"barTopInset {inset}")
kk.switch_and_wait(kk.roles()[0])
screens = sorted(kk.screens(), key=lambda s: s["isMain"])
desk = kk.koko_state()
for screen in screens:
    number, zones = kk.shown_zones(screen["key"], desk)
    if len(zones) != 2:
        kk.check(False, f"{screen['name']} shows workspace {number} with {len(zones)} zones, not a two-zone "
                        "layout such as Halves: choose one there in build mode first")
if kk.failures:
    kk.finish()

kk.focus(DOC)
for screen in screens:
    v = screen["visible"]
    zone = min(kk.shown_zones(screen["key"], desk)[1], key=lambda z: z["x"])
    f = kk.snap_into(DOC, screen, zone["x"] + zone["width"] / 2, zone["y"] + zone["height"] / 2)
    top = v["y"] + inset + zone["y"] * (v["h"] - inset)
    kk.check(f and abs(f[1] - top) <= 1,
             f"{DOC_APP} in the left zone of {screen['name']} has its top at {top} (visible top {v['y']} + "
             f"inset {inset}): {f}")
kk.finish()
