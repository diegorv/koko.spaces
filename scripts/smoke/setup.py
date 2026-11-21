"""Opens the windows the other checks use: TextEdit and Calculator in workspace 1,
a Finder window in workspace 2, workspace 3 left empty. New windows can open on
another display, where koko ignores them, so each is moved onto the main one."""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kk
import subprocess

kk.check(kk.switch_and_wait(1), "switch to workspace 1")
kk.activate("TextEdit")
kk.osa('tell application "TextEdit" to close every document saving no')
kk.osa('tell application "TextEdit" to make new document with properties {text:"koko smoke"}')
subprocess.run(["open", "-a", "Calculator"])
kk.sleep(2.5)
kk.move_window("TextEdit", 80, 120)
kk.move_window("Calculator", 900, 150)
kk.sleep(2)
kk.check(kk.switch_and_wait(2), "switch to workspace 2")
subprocess.run(["open", "/System/Library"])
kk.sleep(2.5)
kk.move_window("Finder", 300, 200)
kk.sleep(2)
kk.switch_and_wait(1)
kk.sleep(1)
apps = kk.apps_by_number()
kk.check({"TextEdit", "Calculator"} <= set(apps.get(1, [])), f"workspace 1 holds TextEdit and Calculator: {apps.get(1)}")
kk.check("Finder" in apps.get(2, []), f"workspace 2 holds Finder: {apps.get(2)}")
kk.finish()
