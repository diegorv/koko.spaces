"""On every display in turn, drags setup's doc window (kk.role, a Terminal
window) there by its title bar, which makes it a member of the workspace
that display shows, snaps it into both halves of that display's visible
frame and checks the focus border around it. The main display comes last, so
the window ends in its left half, in HOME (kk.roles(), where setup put it).
Needs a two-zone layout such as Halves in the workspace every display shows,
and a focusBorderColor; setup's free window (a Chrome window) gets no
border. Every label names the app it drove."""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kk

DOC_APP, DOC = kk.role("doc")
FREE_APP, FREE = kk.role("free")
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
    half = v["w"] / 2
    for name, fx in [("right", 0.75), ("left", 0.25)]:
        f = kk.snap_into(DOC, screen, fx)
        x = v["x"] + (half if name == "right" else 0)
        kk.check(f and abs(f[2] - half) <= 2 and abs(f[0] - x) <= 2,
                 f"{DOC_APP} snaps to the {name} half of {screen['name']}: {f}")
    there = kk.shown_on(screen["key"])
    kk.check(kk.frame(DOC) is not None and kk.workspace_of(DOC) == there,
             f"{DOC_APP} is a member of workspace {there}, shown on {screen['name']}")
    f = kk.frame(DOC)
    borders = kk.koko_overlays()
    kk.check(f and any(abs(b["x"] - f[0]) <= 4 and abs(b["w"] - f[2]) <= 8 and abs(b["y"] - f[1]) <= 4
                       for b in borders),
             f"focus border around {DOC_APP} on {screen['name']}: {[(b['x'], b['y'], b['w'], b['h']) for b in borders]}")
kk.focus(FREE)
kk.check(not kk.koko_overlays(), f"no border around free {FREE_APP}")
kk.finish()
