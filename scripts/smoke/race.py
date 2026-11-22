"""An activation followed at once by a switch: once macOS has brought the app
forward, koko's post-scan activation must not pull the desk back. The switch is
sent only after the app is in front; an activation that lands after the switch
legitimately follows its window back.

Runs on one display: `main` (the default) or `other` (kk.chosen_display()).
Every switch names that display, and the other display must keep its
workspace. The windows activated, in turn, are setup's doc and free windows
(kk.role: a Terminal and a Chrome window in HOME) and a single-window app's
window parked in a workspace no display shows, whose activation first takes
the display there: setup's (solo, in OTHER), or when setup launched none,
one of the owner's (kk.SOLO_APPS), left where it is. Each activation raises
that one window (kk.focus), not whichever window of its app was last in
front. With `other`, kk.free_roles first lends it the roles, so it shows
HOME with setup's two windows, and puts both displays back at the end. A
click on its bare desktop makes it the focused display first; the click
needs "Click wallpaper to reveal desktop" set to "Only in Stage Manager",
otherwise the check exits 2.
Every run's label names the app it activated."""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kk
import subprocess, time

HOME, OTHER, AWAY = kk.roles()
KEY, REST = kk.chosen_display(sys.argv)
refusal = kk.pointer_check()
if refusal:
    print(refusal); raise SystemExit(2)
SHOWN = [kk.role("doc"), kk.role("free")]


def parked_solo():
    """(app, window id) of setup's single-window app, or else of a tracked
    window of one of the owner's single-window apps in a numbered workspace
    no display shows, other than HOME and AWAY; None when there is none."""
    solo = kk.role("solo", required=False)
    if solo:
        return solo
    shown = {kk.shown_on(s["key"]) for s in kk.screens() if s["key"]} | {HOME, AWAY, None}
    tracked = kk.tracked_window_ids()
    return next(((app, w["id"]) for app in kk.SOLO_APPS for w in kk.windows_of(app)
                 if w["id"] in tracked and kk.workspace_of(w["id"]) not in shown), None)


give_back = kk.free_roles(KEY, (HOME, OTHER, AWAY), REST)
try:
    screen = kk.screen_with(KEY)
    name = screen["name"] if screen else KEY
    theirs = kk.shown_on(REST) if REST else None
    kk.switch_and_wait(HOME, KEY); kk.sleep(0.8)
    solo = parked_solo()
    print(f"single-window app: {solo[0]} window {solo[1]}" if solo
          else f"no parked window of {kk.SOLO_APPS}: the runs activate {' and '.join(app for app, _ in SHOWN)} only")
    WINDOWS = SHOWN + ([solo] if solo else [])
    p = kk.probe()
    on = {app: (kk.screen_of(w, p) or {}).get("key") if w and w["onscreen"] else None
          for app, w in ((app, kk.window(i, p)) for app, i in SHOWN)}
    kk.check(all(key == KEY for key in on.values()), f"{' and '.join(on)} show on {name}: {on}")
    point, moved = kk.click_bare_desktop(KEY)
    kk.check(point is not None, f"a click on {name}'s bare desktop{moved}")
    runs = 0
    for r in range(5):
        for delay in [0.0, 0.05, 0.15, 0.3]:
            kk.switch_and_wait(HOME, KEY); kk.sleep(0.8)
            app, window_id = WINDOWS[runs % len(WINDOWS)]
            if kk.focused().get("window") == window_id:
                app, window_id = WINDOWS[(runs + 1) % len(WINDOWS)]
            subprocess.Popen([os.path.join(kk.BIN, "ax"), "window", str(window_id), "focus"], stdout=subprocess.DEVNULL)
            kk.wait(lambda: kk.focused().get("window") == window_id, timeout=3, step=0)
            time.sleep(delay)
            kk.switch(AWAY, KEY)
            kk.sleep(1.5)
            runs += 1
            kk.check(kk.shown_on(KEY) == AWAY,
                     f"run {runs}: {app} then a switch {int(delay * 1000)} ms later stays on {AWAY} on {name}")
            if REST is not None:
                kk.check(kk.shown_on(REST) == theirs, f"run {runs}: the other display still shows {theirs}")
    kk.switch_and_wait(HOME, KEY)
finally:
    give_back()
kk.finish()
