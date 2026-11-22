"""On every display in turn, drags TextEdit there by its title bar, which
makes it a member of the workspace that display shows, snaps it into both
halves of that display's visible frame and checks the focus border around
it. The main display comes last, so TextEdit ends in its left half, in HOME
(kk.roles(), where setup put it). Needs a two-zone layout such as Halves in
the workspace every display shows, and a focusBorderColor; Calculator, a free
window, gets no border."""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kk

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

kk.activate("TextEdit")
for screen in screens:
    v = screen["visible"]
    half = v["w"] / 2
    for name, fx in [("right", 0.75), ("left", 0.25)]:
        f = kk.snap_into("TextEdit", screen, fx)
        x = v["x"] + (half if name == "right" else 0)
        kk.check(f and abs(f[2] - half) <= 2 and abs(f[0] - x) <= 2,
                 f"TextEdit snaps to the {name} half of {screen['name']}: {f}")
    window = next((w for w in kk.app_windows("TextEdit") if w["onscreen"]), None)
    there = kk.shown_on(screen["key"])
    kk.check(window is not None and kk.workspace_of(window["id"]) == there,
             f"TextEdit is a member of workspace {there}, shown on {screen['name']}")
    f = kk.shown_frame("TextEdit")
    borders = kk.koko_overlays()
    kk.check(f and any(abs(b["x"] - f[0]) <= 4 and abs(b["w"] - f[2]) <= 8 and abs(b["y"] - f[1]) <= 4
                       for b in borders),
             f"focus border around TextEdit on {screen['name']}: {[(b['x'], b['y'], b['w'], b['h']) for b in borders]}")
kk.activate("Calculator")
kk.check(not kk.koko_overlays(), "no border around free Calculator")
kk.finish()
