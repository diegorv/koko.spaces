"""An activation followed at once by a switch: once macOS has brought the app
forward, koko's post-scan activation must not pull the desk back. The switch is
sent only after the app is in front; an activation that lands after the switch
legitimately follows its window back.

Runs on one display: `main` (the default) or `other` (kk.chosen_display()).
Every switch names that display, its TextEdit and Calculator windows are the
ones activated, and the other display must keep its workspace. With `other`,
kk.free_roles first lends it the roles, so it shows HOME with setup's
TextEdit and Calculator, and puts both displays back at the end. A click on
its bare desktop makes it the focused display first; the click needs "Click
wallpaper to reveal desktop" set to "Only in Stage Manager", otherwise the
check exits 2."""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kk
import subprocess, time

HOME, OTHER, AWAY = kk.roles()
KEY, REST = kk.chosen_display(sys.argv)
refusal = kk.pointer_check()
if refusal:
    print(refusal); raise SystemExit(2)
APPS = ["TextEdit", "Calculator"]
give_back = kk.free_roles(KEY, (HOME, OTHER, AWAY), REST)
try:
    screen = kk.screen_with(KEY)
    name = screen["name"] if screen else KEY
    theirs = kk.shown_on(REST) if REST else None
    kk.switch_and_wait(HOME, KEY); kk.sleep(0.8)
    p = kk.probe()
    on = {app: [(kk.screen_of(w, p) or {}).get("key") for w in kk.app_windows(app, p) if w["onscreen"]] for app in APPS}
    kk.check(all(KEY in keys for keys in on.values()), f"TextEdit and Calculator show on {name}: {on}")
    kk.check(kk.click_bare_desktop(KEY) is not None, f"a click on {name}'s bare desktop")
    runs = 0
    for r in range(5):
        for delay in [0.0, 0.05, 0.15, 0.3]:
            kk.switch_and_wait(HOME, KEY); kk.sleep(0.8)
            app = APPS[runs % 2]
            if kk.front() == app:
                app = APPS[(runs + 1) % 2]
            subprocess.Popen(["osascript", "-e", f'tell application "{app}" to activate'])
            kk.wait(lambda: kk.front() == app, timeout=3, step=0)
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
