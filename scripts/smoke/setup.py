"""Opens the windows the other checks use: TextEdit and Calculator in HOME, a
Finder window in OTHER, EMPTY left empty (kk.roles(): workspaces the main
display can switch to, not the one another display shows). With no empty
one left for EMPTY, it first makes one with ⌃⌥⌘N and Return. New windows can
open on another display, so each is moved onto the main one. With a second
display, a Finder window is moved onto it last, where it becomes a member of
the workspace that display shows, and stays visible through a switch on the
main display."""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kk
import subprocess

home, other, empty = kk.roles()
kk.check(home is not None and other is not None, f"two workspaces for the main display: {kk.main_numbers()}")
if empty is None:
    kk.switch_and_wait(home)
    kk.key(kk.KEY_N); kk.sleep(1.5)
    kk.plain_key(kk.KEY_RETURN); kk.sleep(1.5)
    kk.switch_and_wait(home)
    home, other, empty = kk.roles()
kk.check(empty is not None, f"an empty workspace for EMPTY: {kk.main_numbers()}")

kk.check(kk.switch_and_wait(home), f"switch to workspace {home}")
kk.activate("TextEdit")
kk.osa('tell application "TextEdit" to close every document saving no')
kk.osa('tell application "TextEdit" to make new document with properties {text:"koko smoke"}')
subprocess.run(["open", "-a", "Calculator"])
kk.sleep(2.5)
kk.move_window("TextEdit", 80, 120)
kk.move_window("Calculator", 900, 150)
kk.sleep(2)
kk.check(kk.switch_and_wait(other), f"switch to workspace {other}")
subprocess.run(["open", "/System/Library"])
kk.sleep(2.5)
kk.move_window("Finder", 300, 200)
kk.sleep(2)
kk.switch_and_wait(home)
kk.sleep(1)
apps = kk.apps_by_number()
kk.check({"TextEdit", "Calculator"} <= set(apps.get(home, [])),
         f"workspace {home} holds TextEdit and Calculator: {apps.get(home)}")
kk.check("Finder" in apps.get(other, []), f"workspace {other} holds Finder: {apps.get(other)}")
kk.check(kk.roles() == (home, other, empty), f"the roles stay {home}, {other}, {empty}: {kk.roles()}")

second = next((s for s in kk.screens() if not s["isMain"]), None)
if second is not None:
    subprocess.run(["open", "/Applications"])
    kk.sleep(2.5)
    kk.move_window("Finder", second["x"] + 100, second["y"] + 100)
    kk.sleep(3)
    ids = kk.tracked_window_ids()
    p = kk.probe()
    there = [w for w in kk.app_windows("Finder", p)
             if w["onscreen"] and w["id"] in ids and (kk.screen_of(w, p) or {}).get("key") == second["key"]]
    kk.check(bool(there), f"a Finder window on {second['name']} is tracked")
    kk.switch_and_wait(other)
    kk.switch_and_wait(home)
    p = kk.probe()
    kk.check(all(any(x["id"] == w["id"] and x["onscreen"] for x in p["windows"]) for w in there),
             f"the Finder window on {second['name']} stays visible through switches on the main display")
    kk.check(kk.shown_on(second["key"]) not in (None, home, other),
             f"{second['name']} shows its own workspace: {kk.shown_on(second['key'])}")
kk.finish()
