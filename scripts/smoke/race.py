"""An activation followed at once by a switch: once macOS has brought the app
forward, koko's post-scan activation must not pull the desk back. The switch is
sent only after the app is in front; an activation that lands after the switch
legitimately follows its window back."""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kk
import subprocess, time

HOME, _, AWAY = kk.roles()
APPS = ["TextEdit", "Calculator"]
runs = 0
for r in range(5):
    for delay in [0.0, 0.05, 0.15, 0.3]:
        kk.switch_and_wait(HOME); kk.sleep(0.8)
        app = APPS[runs % 2]
        if kk.front() == app:
            app = APPS[(runs + 1) % 2]
        subprocess.Popen(["osascript", "-e", f'tell application "{app}" to activate'])
        kk.wait(lambda: kk.front() == app, timeout=3, step=0)
        time.sleep(delay)
        kk.switch(AWAY)
        kk.sleep(1.5)
        runs += 1
        kk.check(kk.active_number() == AWAY, f"run {runs}: {app} then a switch {int(delay * 1000)} ms later stays on {AWAY}")
kk.switch_and_wait(HOME)
kk.finish()
