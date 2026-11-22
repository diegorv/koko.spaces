"""The name prompt, Rename… and Esc, focus after the last send and after a
switch to an empty workspace, and show all with a minimized window. Expects
setup's windows (kk.roles(): TextEdit and Calculator in HOME, a Finder window
parked in OTHER, EMPTY empty), HOME active. Relaunches koko first: the first
prompt after a launch is the one whose name selection has failed before."""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kk

HOME, OTHER, EMPTY = kk.roles()
kk.check(kk.relaunch(), "koko quits and launches again")
kk.switch_and_wait(HOME)
count = len(kk.snap()["workspaces"])

# The first prompt after launch: the pre-filled name is selected, typing replaces it, Esc cancels.
kk.key(kk.KEY_N); kk.sleep(1.5)
w = kk.ax_window("New workspace")
field = w["fields"][0] if w and w["fields"] else {}
kk.check(field.get("value") and field.get("selected") == field.get("value"), f"pre-filled name is selected: {field}")
kk.type_text("zz"); kk.sleep(0.5)
w = kk.ax_window("New workspace")
kk.check(w and w["fields"][0]["value"] == "zz", "typing replaces the pre-filled name")
kk.plain_key(kk.KEY_ESC); kk.sleep(1.5)
kk.check("New workspace" not in kk.titles() and len(kk.snap()["workspaces"]) == count and kk.active_number() == HOME,
         f"Esc cancels the new workspace and returns to workspace {HOME}")

# Rename… in build mode: the first Esc closes only the prompt, the second leaves build mode.
kk.key(kk.KEY_M); kk.sleep(1.5)
kk.menu_click("Rename…"); kk.sleep(1.2)
kk.check("Rename workspace" in kk.titles(), "Rename… opens its prompt in build mode")
kk.plain_key(kk.KEY_ESC); kk.sleep(1.2)
kk.check("Rename workspace" not in kk.titles() and "Build mode" in kk.titles(), "first Esc closes the prompt, build mode stays")
kk.plain_key(kk.KEY_ESC); kk.sleep(1.2)
kk.check("Build mode" not in kk.titles(), "second Esc leaves build mode")

# Rename… while the new workspace prompt is open: no second prompt after Create.
kk.key(kk.KEY_N); kk.sleep(1.5)
kk.menu_click("Rename…"); kk.sleep(1.2)
kk.plain_key(kk.KEY_RETURN); kk.sleep(2.5)
kk.check("Rename workspace" not in kk.titles(), "no Rename prompt appears after creating the workspace")
created = kk.active_number()
# Clean up: delete the created workspace (active) through the menu and its alert.
kk.delete_active_workspace()
if "Build mode" in kk.titles():
    kk.plain_key(kk.KEY_ESC); kk.sleep(1)
kk.check(len(kk.snap()["workspaces"]) == count and kk.active_number() == HOME,
         f"workspace {created} deleted, back on {HOME}")

# Sending the last shown window away leaves no invisible window with the keyboard.
kk.activate("Calculator"); kk.key(kk.DIGIT[EMPTY], kk.SHIFT_MODS); kk.sleep(1.2)
kk.activate("TextEdit"); kk.key(kk.DIGIT[EMPTY], kk.SHIFT_MODS); kk.sleep(1.5)
kk.check(kk.apps_by_number().get(HOME) == [], f"both windows sent to workspace {EMPTY}")
kk.check(kk.front() not in ("TextEdit", "Calculator"), f"after the last send the front app is not a parked one: {kk.front()}")
kk.check_keyboard_not_parked("after the last send")
kk.check(kk.active_number() == HOME,
         f"after the last send the desk stays on workspace {HOME}: {kk.active_number()}")
kk.switch_and_wait(EMPTY)
for app in ["Calculator", "TextEdit"]:
    kk.activate(app); kk.key(kk.DIGIT[HOME], kk.SHIFT_MODS); kk.sleep(1.2)
kk.switch_and_wait(HOME)

# A switch to an empty workspace leaves no invisible window with the keyboard.
kk.activate("TextEdit")
kk.check(kk.switch_and_wait(EMPTY) and kk.apps_by_number().get(EMPTY) == [], f"switch to the empty workspace {EMPTY}")
kk.sleep(1)
kk.check_keyboard_not_parked("after a switch to an empty workspace")
kk.check(kk.active_number() == EMPTY,
         f"after the switch the desk stays on workspace {EMPTY}: {kk.active_number()}")
kk.switch_and_wait(HOME)

# Show all brings parked windows back but leaves a minimized one minimized.
kk.osa('tell application "TextEdit" to set miniaturized of window 1 to true'); kk.sleep(1.5)
kk.switch_and_wait(OTHER)
kk.key(kk.DIGIT[0]); kk.sleep(2)
kk.check(kk.shown_frame("Calculator") is not None, "show all brings the parked Calculator back")
kk.check(kk.osa('tell application "TextEdit" to get miniaturized of window 1') == "true", "show all leaves minimized TextEdit minimized")
kk.switch_and_wait(HOME)
kk.osa('tell application "TextEdit" to set miniaturized of window 1 to false'); kk.sleep(1.5)
kk.check("TextEdit" in kk.apps_by_number().get(HOME, []), f"TextEdit is still in workspace {HOME} once restored")
kk.finish()
