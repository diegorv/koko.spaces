"""The name prompt, Rename… and Esc, focus after the last send and after a
switch to an empty workspace, and show all with a minimized window, on one
display: `main` (the default) or `other` (kk.chosen_display()). Expects
setup's windows (kk.roles() and kk.role(): its doc and free windows, a
Terminal and a Chrome window, in HOME, a Finder window parked in OTHER, EMPTY
empty), HOME on the main display. Relaunches koko
first: the first prompt after a launch is the one whose name selection has
failed before.

Every switch names the display (kk.switch with its key), a click on its bare
desktop makes it the focused display before ⌃⌥⌘N and ⌃⌥⌘M, and the name
prompt and the build panel must sit inside its frame (ax's window frames).
After each step the other display still shows its workspace. With `other`,
the main display shows HOME, so kk.free_roles first lends the roles to the
other display, which then shows HOME with those two windows, and puts both
displays back at the end. When the owner's windows cover that display, the
click's step moves them aside and back (kk.click_bare_desktop). The click
needs "Click wallpaper to reveal desktop" set to "Only in Stage Manager";
otherwise the check exits 2. Every label about a window names its app."""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kk

HOME, OTHER, EMPTY = kk.roles()
DOC_APP, DOC = kk.role("doc")
FREE_APP, FREE = kk.role("free")
KEY, REST = kk.chosen_display(sys.argv)
refusal = kk.pointer_check()
if refusal:
    print(refusal); raise SystemExit(2)
kk.check(kk.relaunch(), "koko quits and launches again")
give_back = kk.free_roles(KEY, (HOME, OTHER, EMPTY), REST)
SCREEN = kk.screen_with(KEY)
NAME = SCREEN["name"] if SCREEN else KEY
THEIRS = kk.shown_on(REST) if REST else None


def rest_unchanged(label):
    if REST is not None:
        kk.check(kk.shown_on(REST) == THEIRS, f"{label}: the other display still shows {THEIRS}: {kk.shown_on(REST)}")


def on_this_display(title, label):
    w = kk.ax_window(title)
    kk.check(w is not None and SCREEN is not None and kk.inside(w["frame"], SCREEN),
             f"{label} on {NAME}: {w and w['frame']}")


def switch(n):
    return kk.switch_and_wait(n, KEY)


def click_bare_desktop():
    point, moved = kk.click_bare_desktop(KEY)
    kk.check(point is not None, f"a click on {NAME}'s bare desktop{moved}")


try:
    switch(HOME)
    count = len(kk.snap()["workspaces"])

    # The first prompt after launch: on this display, the pre-filled name is selected, typing replaces it, Esc cancels.
    click_bare_desktop()
    kk.key(kk.KEY_N); kk.sleep(1.5)
    on_this_display("New workspace", "the name prompt opens")
    w = kk.ax_window("New workspace")
    field = w["fields"][0] if w and w["fields"] else {}
    kk.check(field.get("value") and field.get("selected") == field.get("value"), f"pre-filled name is selected: {field}")
    kk.type_text("zz"); kk.sleep(0.5)
    w = kk.ax_window("New workspace")
    kk.check(w and w["fields"][0]["value"] == "zz", "typing replaces the pre-filled name")
    kk.plain_key(kk.KEY_ESC); kk.sleep(1.5)
    kk.check("New workspace" not in kk.titles() and len(kk.snap()["workspaces"]) == count and kk.shown_on(KEY) == HOME,
             f"Esc cancels the new workspace and returns {NAME} to workspace {HOME}")
    rest_unchanged("after Esc")

    # Rename… in build mode: the first Esc closes only the prompt, the second leaves build mode.
    click_bare_desktop()
    kk.key(kk.KEY_M); kk.sleep(1.5)
    on_this_display("Build mode", "the build panel opens")
    title = kk.rename_title(KEY)
    out = kk.menu_click(title); kk.sleep(1.2)
    kk.check(not out.startswith("ERROR"), f"the menu shows {title}: {out}")
    kk.check("Rename workspace" in kk.titles(), "Rename… opens its prompt in build mode")
    kk.plain_key(kk.KEY_ESC); kk.sleep(1.2)
    kk.check("Rename workspace" not in kk.titles() and "Build mode" in kk.titles(), "first Esc closes the prompt, build mode stays")
    kk.plain_key(kk.KEY_ESC); kk.sleep(1.2)
    kk.check("Build mode" not in kk.titles(), "second Esc leaves build mode")
    rest_unchanged("after build mode")

    # Rename… while the new workspace prompt is open: no second prompt after Create.
    click_bare_desktop()
    kk.key(kk.KEY_N); kk.sleep(1.5)
    title = kk.rename_title(KEY)
    out = kk.menu_click(title); kk.sleep(1.2)
    kk.check(not out.startswith("ERROR"), f"the menu shows {title}: {out}")
    kk.plain_key(kk.KEY_RETURN); kk.sleep(2.5)
    kk.check("Rename workspace" not in kk.titles(), "no Rename prompt appears after creating the workspace")
    on_this_display("Build mode", "the build panel of the new workspace opens")
    created = kk.shown_on(KEY)
    rest_unchanged("after creating a workspace")
    # Clean up: delete the created workspace (shown on this display) through the menu and its alert.
    kk.delete_shown_workspace(KEY)
    if "Build mode" in kk.titles():
        kk.plain_key(kk.KEY_ESC); kk.sleep(1)
    kk.check(len(kk.snap()["workspaces"]) == count and kk.shown_on(KEY) == HOME,
             f"workspace {created} deleted, {NAME} back on {HOME}")
    rest_unchanged("after the delete")

    # Sending the last shown window away leaves no invisible window with the keyboard.
    for window_id in (FREE, DOC):
        if kk.focus(window_id):
            kk.key(kk.DIGIT[EMPTY], kk.SHIFT_MODS); kk.sleep(1.5)
    kk.check(kk.apps_by_number().get(HOME) == [], f"{FREE_APP} and {DOC_APP} sent to workspace {EMPTY}")
    # The owner's windows of the same apps may show on the other display, so
    # the front app may be Chrome or Terminal legitimately: the sent windows
    # are what must not have the keyboard.
    kk.check(kk.focused().get("window") not in (DOC, FREE),
             f"after the last send neither sent window ({DOC_APP} {DOC}, {FREE_APP} {FREE}) has the keyboard: {kk.focused()}")
    kk.check_keyboard_not_parked("after the last send")
    kk.check(kk.shown_on(KEY) == HOME,
             f"after the last send {NAME} stays on workspace {HOME}: {kk.shown_on(KEY)}")
    rest_unchanged("after the last send")
    switch(EMPTY)
    for window_id in (FREE, DOC):
        if kk.focus(window_id):
            kk.key(kk.DIGIT[HOME], kk.SHIFT_MODS); kk.sleep(1.2)
    switch(HOME)

    # A switch to an empty workspace leaves no invisible window with the keyboard.
    kk.focus(DOC)
    kk.check(switch(EMPTY) and kk.apps_by_number().get(EMPTY) == [],
             f"switch {NAME} to the empty workspace {EMPTY} from the {DOC_APP} window")
    kk.sleep(1)
    kk.check_keyboard_not_parked("after a switch to an empty workspace")
    kk.check(kk.shown_on(KEY) == EMPTY,
             f"after the switch {NAME} stays on workspace {EMPTY}: {kk.shown_on(KEY)}")
    rest_unchanged("after a switch to an empty workspace")
    switch(HOME)

    # Show all brings parked windows back but leaves a minimized one minimized.
    kk.window_action(DOC, "minimize"); kk.sleep(1.5)
    switch(OTHER)
    kk.key(kk.DIGIT[0]); kk.sleep(2)
    kk.check(kk.frame(FREE) is not None, f"show all brings the parked {FREE_APP} window back")
    kk.check(kk.window_action(DOC, "minimized") == "true", f"show all leaves the minimized {DOC_APP} window minimized")
    switch(HOME)
    kk.window_action(DOC, "unminimize"); kk.sleep(1.5)
    kk.check(kk.workspace_of(DOC) == HOME, f"the {DOC_APP} window is still in workspace {HOME} once restored")
    rest_unchanged("after show all")
finally:
    give_back()
kk.finish()
