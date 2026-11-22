"""Drags TextEdit into each half of the main display and back, and checks the
focus border around it. Needs a two-zone layout such as Halves on HOME
(kk.roles(), where setup put TextEdit) and a focusBorderColor; Calculator, a
free window, gets no border."""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kk

kk.switch_and_wait(kk.roles()[0])
kk.activate("TextEdit")
m = kk.main_screen()
for name, fx in [("right", 0.75), ("left", 0.25)]:
    f = kk.shown_frame("TextEdit")
    kk.drag(f[0] + f[2] / 2, f[1] + 12, m["x"] + m["w"] * fx, m["y"] + m["h"] * 0.55)
    kk.sleep(2)
    f = kk.shown_frame("TextEdit")
    half = m["w"] / 2
    kk.check(f and abs(f[2] - half) <= 2 and abs(f[0] - (m["x"] + (half if name == "right" else 0))) <= 2,
             f"TextEdit snaps to the {name} half: {f}")
borders = kk.koko_overlays()
f = kk.shown_frame("TextEdit")
kk.check(any(abs(b["x"] - f[0]) <= 4 and abs(b["w"] - f[2]) <= 8 for b in borders), f"focus border around TextEdit: {[(b['x'], b['y'], b['w'], b['h']) for b in borders]}")
kk.activate("Calculator")
kk.check(not kk.koko_overlays(), "no border around free Calculator")
kk.finish()
