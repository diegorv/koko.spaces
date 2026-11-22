"""Helpers for driving koko.spaces on the real Mac from the smoke checks.

Run through scripts/smoke.sh, which builds the Swift tools into
KOKO_SMOKE_BIN. Workspaces are addressed by number; snapshot.json's `active`
is a workspace id, so active_number() maps it. Every display shows a
workspace of its own, and the windows on it are its members; most checks
drive the main display's, so they pick their workspaces from main_numbers()
through roles(). prompts and race take a display (chosen_display()) and
lend it those roles with free_roles().

shown_on() reads the snapshot's `displays`. main_numbers(), screens(),
workspace_of() and the window-id helpers read state.json, koko's runtime
state (schema 2): its `desk.shown` keyed by display key, its `displays` and
its `windows`. They change with that schema.
"""
import json, os, re, subprocess, time, urllib.parse

BIN = os.environ.get("KOKO_SMOKE_BIN", "")
SNAP = os.path.expanduser("~/Library/Application Support/dev.diegorv.koko-spaces/snapshot.json")
STATE = os.path.expanduser("~/Library/Application Support/dev.diegorv.koko-spaces/state.json")
SETTINGS = os.path.expanduser("~/Library/Application Support/dev.diegorv.koko-spaces/settings.json")
KOKO_CLI = [os.path.expanduser("~/.local/bin/koko"),
            os.path.expanduser("~/Applications/koko.spaces.app/Contents/MacOS/koko")]
BUNDLE = "dev.diegorv.koko-spaces"
MODS = "{control down, option down, command down}"
SHIFT_MODS = "{control down, option down, command down, shift down}"
# US-layout key codes: koko registers hotkeys by key position.
DIGIT = {1: 18, 2: 19, 3: 20, 4: 21, 5: 23, 6: 22, 7: 26, 8: 28, 9: 25, 0: 29}
KEY_N, KEY_M, KEY_ESC, KEY_RETURN = 45, 46, 53, 36
MENU = 'tell application "System Events" to tell process "KokoSpaces"'

failures = []


def check(ok, label):
    print(f"{'PASS' if ok else 'FAIL'}  {label}")
    if not ok:
        failures.append(label)


def finish():
    print(f"\n{len(failures)} failed" if failures else "\nall passed")
    raise SystemExit(1 if failures else 0)


def sleep(s):
    time.sleep(s)


def snap():
    with open(SNAP) as f:
        return json.load(f)


def active_number():
    d = snap()
    return {w["id"]: w["number"] for w in d["workspaces"]}.get(d["active"])


def apps_by_number():
    return {w["number"]: [a["appName"] for a in w["apps"]] for w in snap()["workspaces"]}


def state():
    with open(STATE) as f:
        return json.load(f)


def settings():
    """koko's settings.json, or {} when there is none."""
    try:
        with open(SETTINGS) as f:
            return json.load(f)
    except FileNotFoundError:
        return {}


def koko_state():
    """What the installed `koko state` prints: the displays, the workspace
    each shows, and every workspace's windows and zones."""
    cli = next(p for p in KOKO_CLI if os.path.exists(p))
    return json.loads(subprocess.run([cli, "state"], capture_output=True, text=True, check=True).stdout)


def shown_zones(key, desk=None):
    """(number, zones) of the workspace koko state says the display with
    this key shows; zones are fractions of that display's visible frame."""
    desk = desk or koko_state()
    shown = next((d["activeWorkspace"] for d in desk["displays"] if d["id"] == key), None)
    workspace = next((w for w in desk["workspaces"] if w["id"] == shown), None)
    return (workspace["number"], workspace["zones"]) if workspace else (None, [])


def snap_into(app, screen, fx, fy=0.55):
    """Drags the app's shown window by its title bar until the cursor is at
    (fx, fy) of the screen's visible frame, and returns its frame after the
    drop, or None when it shows nowhere."""
    f = shown_frame(app)
    if f is None:
        return None
    v = screen["visible"]
    drag(f[0] + f[2] / 2, f[1] + 12, v["x"] + v["w"] * fx, v["y"] + v["h"] * fy)
    sleep(2)
    return shown_frame(app)


def display_key(display_id):
    """A display's key in state.json's desk maps."""
    return f"{display_id['uuid']}#{display_id['index']}"


def main_numbers():
    """The numbered workspaces not shown on a display other than the main one, in order."""
    s = state()
    main = {display_key(d["id"]) for d in s["displays"] if d["isMain"]}
    elsewhere = {w for k, w in s["desk"]["shown"].items() if k not in main}
    return sorted(w["number"] for w in s["workspaces"] if w.get("number") is not None and w["id"] not in elsewhere)


def shown_on(key):
    """The number of the workspace the snapshot's `displays` says the display
    with this key shows, or None for a display the snapshot does not list or
    an unnumbered workspace."""
    d = snap()
    workspace = next((x["active"] for x in d["displays"] if x["id"] == key), None)
    return next((w["number"] for w in d["workspaces"] if w["id"] == workspace), None)


def workspace_of(window_id):
    """The number of the workspace state.json holds the tracked window with
    this CoreGraphics id in, or None for a window koko does not track or an
    unnumbered workspace."""
    s = state()
    key = next((k for k, w in s["windows"].items() if w["binding"]["windowID"] == window_id), None)
    if key is None:
        return None
    workspace = next((w for w in s["workspaces"] if any(str(m.get("window")) == key for m in w["members"].values())),
                     None)
    return workspace.get("number") if workspace else None


def roles():
    """(HOME, OTHER, EMPTY): the first two of main_numbers(), then the next
    one with no windows, or None when there is none. setup opens its windows
    in HOME and OTHER and leaves EMPTY empty."""
    numbers = main_numbers()
    apps = apps_by_number()
    home, other = (numbers + [None, None])[:2]
    empty = next((n for n in numbers[2:] if not apps.get(n)), None)
    return home, other, empty


def wait(pred, timeout=4.0, step=0.05):
    end = time.time() + timeout
    while time.time() < end:
        if pred():
            return True
        time.sleep(step)
    return False


def main_key():
    """The main display's key in state.json's desk maps."""
    return next(display_key(d["id"]) for d in state()["displays"] if d["isMain"])


def switch(n, display=None):
    """Opens koko://switch for workspace n on the display with this key, the
    main display's when None, so the checks act on the main display wherever
    the focus is. The key's # is percent-encoded: a raw one starts the URL's
    fragment."""
    key = display if display is not None else main_key()
    subprocess.run(["open", f"koko://switch?number={n}&display={urllib.parse.quote(key, safe='')}"], check=True)


def switch_and_wait(n, display=None):
    """Switches the display with this key (the main display when None) to
    workspace n and waits until it shows n."""
    switch(n, display)
    ok = wait(lambda: (active_number() if display is None else shown_on(display)) == n)
    time.sleep(0.5)
    return ok


def chosen_display(argv):
    """(key, rest) for a check's display argument: `main` (the default) or
    `other`, the display that is not main; rest is the other display's key,
    None with one display. Exits 2 for `other` with one display and for any
    other argument."""
    choice = argv[1] if len(argv) > 1 else "main"
    displays = state()["displays"]
    main = next(display_key(d["id"]) for d in displays if d["isMain"])
    other = next((display_key(d["id"]) for d in displays if not d["isMain"]), None)
    if choice not in ("main", "other"):
        print(f"unknown display {choice!r}: main or other"); raise SystemExit(2)
    if choice == "other" and other is None:
        print("other needs a second display"); raise SystemExit(2)
    return (main, other) if choice == "main" else (other, main)


def free_roles(key, roles, rest):
    """Lets the display with `key` switch to each of `roles` (numbers), which
    the display with key `rest` may show: a switch to a workspace another
    display shows only moves focus there. With two displays the only
    workspace left for `rest` is the one `key` shows, so `key` first moves to
    a role `rest` does not show and `rest` takes `key`'s old workspace.
    Returns a function that puts both back."""
    theirs = shown_on(rest) if rest is not None else None
    if theirs is None or theirs not in roles:
        return lambda: None
    own = shown_on(key)
    if own is None:
        check(False, f"display {key} shows a numbered workspace, so roles can be freed")
        return lambda: None
    spare =next(n for n in roles if n != theirs)
    switch_and_wait(spare, key)
    switch_and_wait(own, rest)

    def undo():
        switch_and_wait(spare, key)
        switch_and_wait(theirs, rest)
        switch_and_wait(own, key)
    return undo


def is_running():
    return osa(f'application id "{BUNDLE}" is running') == "true"


def relaunch():
    """Quits koko, which unparks every window before it exits, and opens the
    installed copy again, so the next prompt is the first after a launch.
    True once it runs again; the sleep leaves it time to re-match the windows
    and resume the desk."""
    osa(f'tell application id "{BUNDLE}" to quit')
    if not wait(lambda: not is_running(), timeout=10, step=0.2):
        return False
    subprocess.run(["open", os.path.expanduser("~/Applications/koko.spaces.app")], check=True)
    ok = wait(is_running, timeout=10, step=0.2)
    time.sleep(3)
    return ok


def osa(*lines):
    args = ["osascript"]
    for line in lines:
        args += ["-e", line]
    r = subprocess.run(args, capture_output=True, text=True)
    return r.stdout.strip() if r.returncode == 0 else f"ERROR: {r.stderr.strip()}"


def key(code, mods=MODS):
    return osa(f'tell application "System Events" to key code {code} using {mods}')


def plain_key(code):
    return osa(f'tell application "System Events" to key code {code}')


def type_text(text):
    return osa(f'tell application "System Events" to keystroke "{text}"')


def front():
    asn = subprocess.run(["lsappinfo", "front"], capture_output=True, text=True).stdout.strip()
    out = subprocess.run(["lsappinfo", "info", "-only", "name", asn], capture_output=True, text=True).stdout
    m = re.search(r'"LSDisplayName"="([^"]*)"', out)
    return m.group(1) if m else ""


def activate(app):
    osa(f'tell application "{app}" to activate')
    wait(lambda: front() == app)
    time.sleep(0.8)


def tool(name, *args):
    return subprocess.run([os.path.join(BIN, name), *map(str, args)], capture_output=True, text=True).stdout


def probe():
    return json.loads(tool("probe"))


def rect(d):
    return (d["x"], d["y"], d["x"] + d["w"], d["y"] + d["h"])


def overlap(a, b):
    w = min(a[2], b[2]) - max(a[0], b[0])
    h = min(a[3], b[3]) - max(a[1], b[1])
    return (w, h) if w > 0 and h > 0 else None


def app_windows(owner, p=None):
    p = p or probe()
    return [w for w in p["windows"] if w["owner"] == owner and w["layer"] == 0 and w["w"] > 80 and w["h"] > 80]


def shown_frame(app, p=None):
    w = [w for w in app_windows(app, p) if w["onscreen"]]
    return (w[0]["x"], w[0]["y"], w[0]["w"], w[0]["h"]) if w else None


def visible_on(win, p):
    """Per display, the part of the window inside it (w, h), or None."""
    return {s["name"]: overlap(rect(win), rect(s)) for s in p["screens"]}


def main_screen(p=None):
    return next(s for s in (p or probe())["screens"] if s["main"])


def screens(p=None):
    """The probe's screens, each with its state.json display `key` (None when
    koko has not seen it yet). The probe prints no display id, so a screen is
    matched to the display with the same frame (both in CG top-left space)."""
    p = p or probe()
    displays = state()["displays"]
    result = []
    for sc in p["screens"]:
        match = next((d for d in displays
                      if (d["frame"]["x"], d["frame"]["y"], d["frame"]["width"], d["frame"]["height"])
                      == (sc["x"], sc["y"], sc["w"], sc["h"])), None)
        result.append({**sc, "key": display_key(match["id"]) if match else None,
                       "isMain": match["isMain"] if match else sc["main"]})
    return result


def screen_of(window, p=None):
    """The screen (as screens() gives it) that holds the centre of a probe
    window, or None when it is on no screen."""
    x, y = window["x"] + window["w"] / 2, window["y"] + window["h"] / 2
    return next((s for s in screens(p) if s["x"] <= x < s["x"] + s["w"] and s["y"] <= y < s["y"] + s["h"]), None)


def koko_overlays(p=None):
    p = p or probe()
    return [w for w in p["windows"] if w["owner"] == "koko.spaces" and w["onscreen"] and w["layer"] != 0]


def ax():
    return json.loads(tool("ax", BUNDLE) or "[]")


def ax_window(title):
    return next((w for w in ax() if w["title"] == title), None)


def parked_window_ids():
    """The CoreGraphics ids of the windows koko has parked, from its runtime state."""
    windows = state()["windows"].values()
    return {w["binding"]["windowID"] for w in windows if "parked" in w["visibility"]}


def tracked_window_ids():
    """The CoreGraphics ids of every window koko tracks, from its runtime state."""
    return {w["binding"]["windowID"] for w in state()["windows"].values()}


def check_keyboard_not_parked(label):
    """Checks that the window holding the keyboard, the front app's focused
    window, is not a parked one. No window passes only with koko in front,
    which shows none when the active workspace has no shown member, so a
    probe that cannot read the focused window fails."""
    d = json.loads(tool("ax", "focused") or "{}")
    window = d.get("window")
    if window is None:
        ok = d.get("bundle") == BUNDLE
    else:
        ok = window not in parked_window_ids()
    check(ok, f"{label}, the keyboard is not with a parked window: {d.get('app')} window {window}")


def titles():
    return [w["title"] for w in ax()]


def press(window, button):
    return tool("ax", BUNDLE, "press", window, button).strip()


def drag(x1, y1, x2, y2):
    tool("drag", x1, y1, x2, y2)


def pointer_check():
    """None when the pointer tool may click the bare desktop, else why not
    ("Click wallpaper to reveal desktop" must be "Only in Stage Manager")."""
    r = subprocess.run([os.path.join(BIN, "pointer"), "check"], capture_output=True, text=True)
    return None if r.returncode == 0 else r.stderr.strip()


def click(x, y):
    """Clicks at (x, y) in CG coordinates; on a bare desktop, that display
    becomes koko's focused display."""
    tool("pointer", x, y)


def screen_with(key, p=None):
    """The screen (as screens() gives it) of the display with this key, or None."""
    return next((s for s in screens(p) if s["key"] == key), None)


def bare_point(screen, p=None):
    """A point of `screen`'s visible frame that no shown window covers, or None."""
    p = p or probe()
    sc = next(s for s in p["screens"] if (s["x"], s["y"]) == (screen["x"], screen["y"]))
    v = sc["visible"]
    windows = [rect(w) for w in p["windows"] if w["onscreen"] and w["layer"] == 0]
    for fy in (0.9, 0.5, 0.1):
        for fx in (0.95, 0.05, 0.5, 0.75, 0.25):
            x, y = v["x"] + v["w"] * fx, v["y"] + v["h"] * fy
            if not any(r[0] <= x < r[2] and r[1] <= y < r[3] for r in windows):
                return x, y
    return None


def click_bare_desktop(key):
    """Clicks a bare point of the display with this key, which makes it koko's
    focused display. The point clicked, or None when it found none."""
    screen = screen_with(key)
    point = bare_point(screen) if screen else None
    if point is not None:
        click(*point)
        time.sleep(1)
    return point


def inside(frame, screen):
    """Whether a frame ({x, y, w, h}, CG coordinates) lies within the screen's frame."""
    return (screen["x"] <= frame["x"] and frame["x"] + frame["w"] <= screen["x"] + screen["w"]
            and screen["y"] <= frame["y"] and frame["y"] + frame["h"] <= screen["y"] + screen["h"])


def menu_click(title):
    return osa(f'{MENU} to click menu bar item 1 of menu bar 2', "delay 0.6",
               f'{MENU} to click menu item "{title}" of menu 1 of menu bar item 1 of menu bar 2')


def move_window(process, x, y):
    return osa(f'tell application "System Events" to tell process "{process}" to set position of window 1 to {{{x}, {y}}}')


def click_alert_button(title):
    return osa(MENU, "repeat with w in windows", f'if exists button "{title}" of w then click button "{title}" of w',
               "end repeat", "end tell")


def delete_shown_workspace(key):
    """Deletes the workspace the display with this key shows through the
    menu's Delete submenu and confirms the alert. True when the alert showed."""
    d = snap()
    shown = next(x["active"] for x in d["displays"] if x["id"] == key)
    w = next(w for w in d["workspaces"] if w["id"] == shown)
    row = w["name"] if w["number"] is None else f'{w["number"]} · {w["name"]}'
    delete = 'menu item "Delete" of menu 1 of menu bar item 1 of menu bar 2'
    subprocess.Popen(["osascript", "-e", f'{MENU} to click menu bar item 1 of menu bar 2', "-e", "delay 0.6",
                      "-e", f'{MENU} to click {delete}', "-e", "delay 0.6",
                      "-e", f'{MENU} to click menu item "{row}" of menu 1 of {delete}'],
                     stdout=subprocess.DEVNULL)
    asked = wait(lambda: any("Delete" in w["buttons"] for w in ax()), timeout=6, step=0.2)
    time.sleep(0.5)
    click_alert_button("Delete")
    time.sleep(2)
    return asked
