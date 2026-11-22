"""Opens the windows the other checks use, each recorded with its role
(kk.open_window, kk.role) so teardown closes only those: a Terminal window
(doc) and a Chrome window (free) in HOME, a Finder window (other) in OTHER,
EMPTY left empty (kk.roles(): workspaces the main display can switch to, not
the one another display shows). With no empty one left for EMPTY, it first
makes one with ⌃⌥⌘N and Return. It also launches the first single-window app
of kk.SOLO_APPS that is installed and not running (solo) in OTHER, for race;
with every one of them already running it says so and opens none (race then
looks for a parked window of the owner's). New windows can open on another
display, so each is moved onto the main one. With a second display, a
Finder window (second) is moved onto it last, where it becomes a member of
the workspace that display shows, and stays visible through a switch on the
main display."""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kk

DOC, FREE = "Terminal", "Google Chrome"


def finder_window(folder):
    """Finder's command for a new window on `folder`; `open` would bring an
    owner's window already showing it forward and open none."""
    return ["osascript", "-e",
            f'tell application "Finder" to make new Finder window to (POSIX file "{folder}" as alias)']


home, other, empty = kk.roles()
kk.check(home is not None and other is not None, f"two workspaces for the main display: {kk.main_numbers()}")
if empty is None:
    kk.switch_and_wait(home)
    kk.key(kk.KEY_N); kk.sleep(1.5)
    kk.plain_key(kk.KEY_RETURN); kk.sleep(1.5)
    kk.switch_and_wait(home)
    home, other, empty = kk.roles()
kk.check(empty is not None, f"an empty workspace for EMPTY: {kk.main_numbers()}")

main = kk.main_screen()
kk.check(kk.switch_and_wait(home), f"switch to workspace {home}")
owners_terminal = {w["id"] for w in kk.windows_of(DOC)}
doc = kk.open_window(DOC, "doc")
free = kk.open_window(FREE, "free")
for window_id, fx in ((doc, 0.05), (free, 0.5)):
    if window_id is not None:
        kk.move_onto(window_id, main, fx)
kk.sleep(2)
kk.check(kk.switch_and_wait(other), f"switch to workspace {other}")
finder = kk.open_window("Finder", "other", finder_window("/System/Library"))
solo = next((app for app in kk.SOLO_APPS
             if os.path.exists(kk.APPS[app]["path"]) and not kk.running(kk.APPS[app]["bundle"])), None)
solo_id = kk.open_window(solo, "solo") if solo else None
if solo is None:
    print(f"every one of {kk.SOLO_APPS} is already running or not installed: setup launches none, and race "
          "activates a parked window of the owner's when it finds one")
for window_id, fx in ((finder, 0.2), (solo_id, 0.3)):
    if window_id is not None:
        kk.move_onto(window_id, main, fx)
kk.sleep(2)
kk.switch_and_wait(home)
kk.sleep(1)
for app, window_id, number in ((DOC, doc, home), (FREE, free, home), ("Finder", finder, other)) + (
        ((solo, solo_id, other),) if solo else ()):
    kk.check(window_id is not None and kk.workspace_of(window_id) == number,
             f"workspace {number} holds the {app} window {window_id}: {kk.workspace_of(window_id) if window_id else None}")
# Any other Terminal window that showed since, which open_window does not
# record (one that showed after it chose doc), takes the keyboard from doc in
# prompts and race.
since = [w["id"] for w in kk.windows_of(DOC) if w["onscreen"] and w["id"] not in owners_terminal]
kk.check(doc is not None and since == [doc], f"the only {DOC} window setup opened is doc {doc}: {since}")
kk.check(kk.roles() == (home, other, empty), f"the roles stay {home}, {other}, {empty}: {kk.roles()}")

second = next((s for s in kk.screens() if not s["isMain"]), None)
if second is not None:
    there = kk.open_window("Finder", "second", finder_window("/Applications"))
    if there is not None:
        kk.move_onto(there, second, 0.05)
        kk.sleep(3)
    p = kk.probe()
    w = kk.window(there, p) if there is not None else None
    kk.check(w is not None and w["onscreen"] and there in kk.tracked_window_ids()
             and (kk.screen_of(w, p) or {}).get("key") == second["key"],
             f"the Finder window {there} on {second['name']} is tracked")
    kk.switch_and_wait(other)
    kk.switch_and_wait(home)
    kk.check(there is not None and kk.frame(there) is not None,
             f"the Finder window {there} on {second['name']} stays visible through switches on the main display")
    kk.check(kk.shown_on(second["key"]) not in (None, home, other),
             f"{second['name']} shows its own workspace: {kk.shown_on(second['key'])}")
kk.finish()
