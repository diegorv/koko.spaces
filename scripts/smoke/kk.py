"""Helpers for driving koko.spaces on the real Mac from the smoke checks.

Run through scripts/smoke.sh, which builds the Swift tools into
KOKO_SMOKE_BIN. Workspaces are addressed by number; snapshot.json's `active`
is a workspace id, so active_number() maps it. Every display shows a
workspace of its own, and the windows on it are its members; most checks
drive the main display's, so they pick their workspaces from main_numbers()
through roles(). prompts and race take a display (chosen_display()) and
lend it those roles with free_roles().

The checks drive the owner's own apps (APPS), which the owner also uses
while they run: open_window() records every window the smoke opens, and
whether it launched the app, in OWNED; role() gives a check setup's window
for a role, and release() closes and quits only what that record holds.
Every action on a window goes by its CoreGraphics id (window_action()), never
by an app's front window, which may be the owner's.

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
            "/Applications/koko.spaces.app/Contents/MacOS/koko"]
BUNDLE = "dev.diegorv.koko-spaces"
MODS = "{control down, option down, command down}"
SHIFT_MODS = "{control down, option down, command down, shift down}"
# US-layout key codes: koko registers hotkeys by key position.
DIGIT = {1: 18, 2: 19, 3: 20, 4: 21, 5: 23, 6: 22, 7: 26, 8: 28, 9: 25, 0: 29}
KEY_N, KEY_M, KEY_ESC, KEY_RETURN = 45, 46, 53, 36
MENU = 'tell application "System Events" to tell process "KokoSpaces"'
# The owner's apps the checks drive: each one's bundle id, where it is
# installed, and how to open one more window of it. `open` opens one whether
# or not the app runs; `more` only while it runs (otherwise `open -a` launches
# it with its first window); an app with neither is used only when the smoke
# launches it. `blank` is in the title of the window `open` gives, which tells
# it from the windows a launch restores. Calculator and TextEdit are not
# among them: a fixed-size single-window app and a plain AppKit document app
# miss what breaks in the owner's real use, Electron, Chrome and terminal
# windows.
APPS = {
    "Terminal": {"bundle": "com.apple.Terminal", "path": "/System/Applications/Utilities/Terminal.app",
                 "more": ["osascript", "-e", 'tell application id "com.apple.Terminal" to do script ""']},
    "iTerm": {"bundle": "com.googlecode.iterm2", "path": "/Applications/iTerm.app",
              "more": ["osascript", "-e",
                       'tell application id "com.googlecode.iterm2" to create window with default profile']},
    "Google Chrome": {"bundle": "com.google.Chrome", "path": "/Applications/Google Chrome.app",
                      "open": ["open", "-na", "Google Chrome", "--args", "--new-window", "about:blank"],
                      "blank": "about:blank"},
    "Visual Studio Code": {"bundle": "com.microsoft.VSCode", "path": "/Applications/Visual Studio Code.app",
                           "open": ["/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code", "-n"]},
    "Finder": {"bundle": "com.apple.finder", "path": "/System/Library/CoreServices/Finder.app"},
    "Spotify": {"bundle": "com.spotify.client", "path": "/Applications/Spotify.app"},
    "WhatsApp": {"bundle": "net.whatsapp.WhatsApp", "path": "/Applications/WhatsApp.app"},
    "KokoBrain": {"bundle": "com.diegorv.kokobrain", "path": "/Applications/KokoBrain.app"},
    "Claude": {"bundle": "com.anthropic.claudefordesktop", "path": "/Applications/Claude.app"},
    "GitHub Desktop": {"bundle": "com.github.GitHubClient", "path": "/Applications/GitHub Desktop.app"},
}
# Single-window apps: setup launches the first one installed and not running for race.
SOLO_APPS = ["Spotify", "WhatsApp", "KokoBrain", "Claude", "GitHub Desktop"]
# The record of what the smoke opened: [{app, id, pid, role, launched}], one per
# window; pid is the window's owner when it opened, the app's own when launched.
OWNED = os.path.join(BIN, "owned.json")
# Seconds an AppleScript call gets before the check fails (run_answered).
ANSWER_TIMEOUT = 10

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


def snap_into(window_id, screen, fx, fy=0.55):
    """Drags the shown window with this CoreGraphics id by its title bar until
    the cursor is at (fx, fy) of the screen's visible frame, and returns its
    frame after the drop, or None when it shows nowhere."""
    f = frame(window_id)
    if f is None:
        return None
    v = screen["visible"]
    drag(f[0] + f[2] / 2, f[1] + 12, v["x"] + v["w"] * fx, v["y"] + v["h"] * fy)
    sleep(2)
    return frame(window_id)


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
    if not re.fullmatch(r"[0-9A-Fa-f-]+#\d+", key):
        raise ValueError(f"not a display key: {key!r}")
    subprocess.run(["open", f"koko://switch?number={int(n)}&display={urllib.parse.quote(key, safe='')}"], check=True)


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
    subprocess.run(["open", "/Applications/koko.spaces.app"], check=True)
    ok = wait(is_running, timeout=10, step=0.2)
    time.sleep(3)
    return ok


def run_answered(args, what):
    """Runs a command (osascript, or an app's command to open a window) and
    returns its CompletedProcess. None, after a failed check naming `what`,
    when an osascript command does not answer within ANSWER_TIMEOUT s, or
    when macOS refuses its Apple event (-1743: the terminal running the smoke
    lacks the Automation permission for that app) or the app lets it time out
    (-1712). osascript waits 2 min for an app by default, and a pending
    Automation prompt holds it until someone answers, so without this a check
    hangs. Any other command (`code -n`, `open -na`) runs to its end: killed
    on a slow cold start, its app could still open a window nothing records."""
    timeout = ANSWER_TIMEOUT if args[0] == "osascript" else None
    try:
        r = subprocess.run(args, capture_output=True, text=True, timeout=timeout)
    except subprocess.TimeoutExpired:
        check(False, f"{what} answers within {ANSWER_TIMEOUT} s")
        return None
    if r.returncode != 0 and ("(-1743)" in r.stderr or "(-1712)" in r.stderr):
        check(False, f"{what} is allowed and answered: {r.stderr.strip()}")
        return None
    return r


def osa(*lines):
    args = ["osascript"]
    for line in lines:
        args += ["-e", line]
    r = run_answered(args, "osascript " + "; ".join(lines))
    if r is None:
        return "ERROR: no answer"
    return r.stdout.strip() if r.returncode == 0 else f"ERROR: {r.stderr.strip()}"


def key(code, mods=MODS):
    return osa(f'tell application "System Events" to key code {code} using {mods}')


def plain_key(code):
    return osa(f'tell application "System Events" to key code {code}')


def type_text(text):
    return osa(f'tell application "System Events" to keystroke "{text}"')


def tool(name, *args):
    return subprocess.run([os.path.join(BIN, name), *map(str, args)], capture_output=True, text=True).stdout


def window_action(window_id, action, *args):
    """Runs `ax window` on the window with this CoreGraphics id: move x y,
    close, focus, minimize, unminimize, minimized or title. Prints ok, failed,
    not found, for minimized true or false, or the title."""
    return tool("ax", "window", window_id, action, *args).strip()


def focused():
    """The front app's name and bundle id and its focused window's id (`ax focused`)."""
    return json.loads(tool("ax", "focused") or "{}")


def focus(window_id):
    """Gives the keyboard to the window with this CoreGraphics id: raises it
    and brings its app to the front, so the owner's other windows of the same
    app stay where they are. Waits until it is the focused window and checks
    that it is, naming its app from OWNED. Returns whether it is, so a caller
    presses no key that would reach the owner's window instead."""
    window_action(window_id, "focus")
    ok = wait(lambda: focused().get("window") == window_id)
    app = next((e["app"] for e in owned() if e["id"] == window_id), "smoke's")
    check(ok, f"the {app} window {window_id} has the keyboard")
    time.sleep(0.8)
    return ok


def move(window_id, x, y):
    return window_action(window_id, "move", round(x), round(y))


def move_onto(window_id, screen, fx=0.05):
    """Moves the window by Accessibility onto `screen`'s visible frame, as far
    in as its size allows, its left edge at fx of the visible width: its centre
    is then on that display, which decides its workspace."""
    w = window(window_id)
    if w is None:
        return
    v = screen["visible"]
    move(window_id, max(v["x"], min(v["x"] + v["w"] * fx, v["x"] + v["w"] - w["w"])),
         max(v["y"], min(v["y"] + 40, v["y"] + v["h"] - w["h"])))


def running(bundle):
    return osa(f'application id "{bundle}" is running') == "true"


def pids(bundle):
    out = osa(f'tell application "System Events" to get unix id of every process whose bundle identifier is "{bundle}"')
    return set() if out.startswith("ERROR") else {int(n) for n in re.findall(r"\d+", out)}


def windows_of(app, p=None):
    """The layer-0 windows bigger than 80 pt of `app` (a key of APPS), by its processes' pids."""
    owners = pids(APPS[app]["bundle"])
    p = p or probe()
    return [w for w in p["windows"] if w["pid"] in owners and w["layer"] == 0 and w["w"] > 80 and w["h"] > 80]


def owned():
    try:
        with open(OWNED) as f:
            return json.load(f)
    except FileNotFoundError:
        return []


def write_owned(entries):
    with open(OWNED, "w") as f:
        json.dump(entries, f, indent=1)


def open_window(app, role, command=None):
    """Opens one more window of `app` (a key of APPS), with `command` when
    given (Finder opens a folder), records it in OWNED with its role and
    whether this launched the app, and returns its CoreGraphics id. None,
    after a failed check naming the app, when it is not installed or no new
    window shows within 20 s, or its AppleScript command does not answer
    within ANSWER_TIMEOUT s. An app launched here may also restore the owner's last
    session: when it has a `blank`, or with more than one new window, the
    smoke's is the one whose title holds that `blank`; with no such single
    one, the check fails and records none, so no restored window is driven
    or closed."""
    spec = APPS[app]
    if not os.path.exists(spec["path"]):
        check(False, f"{app} is installed at {spec['path']}")
        return None
    ran = pids(spec["bundle"])
    before = {w["id"] for w in windows_of(app)}
    command = command or spec.get("open") or (spec.get("more") if ran else ["open", "-a", spec["path"]])
    if command is None:
        check(False, f"{app} opens a window: it already runs and the smoke opens no second one")
        return None
    if run_answered(command, f"{app}'s command {command}") is None:
        return None
    # Launched when no process that ran before still runs: an app that was
    # quitting is launched again by its `more` AppleScript.
    launched = not (ran & pids(spec["bundle"]))
    new = []

    def appeared():
        new[:] = [w for w in windows_of(app) if w["onscreen"] and w["id"] not in before]
        return bool(new)
    if not wait(appeared, timeout=20, step=0.5):
        check(False, f"a new {app} window opens")
        return None
    time.sleep(2)
    appeared()
    if not new:
        check(False, f"the new {app} window is still open 2 s after it showed")
        return None
    if (launched and spec.get("blank")) or len(new) > 1:
        blank = spec.get("blank")
        new[:] = [w for w in new if blank and blank in window_action(w["id"], "title")]
        if len(new) != 1:
            check(False, f"one new {app} window opens, or one titled {blank!r} among them: the smoke cannot "
                         "tell its own from the owner's restored ones")
            return None
    write_owned(owned() + [{"app": app, "id": new[0]["id"], "pid": new[0]["pid"], "role": role,
                            "launched": launched}])
    return new[0]["id"]


def role(name, required=True):
    """(app, window id) of the window setup last recorded for this role: doc,
    free, other, second or solo. With none, None, or for a required role a
    message and exit 2."""
    entry = next((e for e in reversed(owned()) if e["role"] == name), None)
    if entry is None and required:
        print(f"no {name} window in {OWNED}: run setup first"); raise SystemExit(2)
    return (entry["app"], entry["id"]) if entry else None


def release(ids):
    """Closes the recorded windows with these ids, quits each app the smoke
    launched for them once no other recorded window of it is left, and drops
    them from OWNED. A window or app not in the record is never touched. A
    record can be stale (teardown skipped, the owner quitting and opening the
    app again, a reboot reusing window ids), so a window closes only while
    its recorded pid still owns it, and an app quits only while its recorded
    pid still runs. Returns the dropped entries, each with `closed`, and
    each app it asked to quit with whether that pid exited within 10 s; one
    that did not keeps running with no record, so the next setup would take
    its windows for the owner's."""
    entries = owned()
    gone = [e for e in entries if e["id"] in ids]
    kept = [e for e in entries if e["id"] not in ids]
    p = probe()
    for e in gone:
        w = window(e["id"], p)
        e["closed"] = w is not None and w["pid"] == e.get("pid") and window_action(e["id"], "close") == "ok"
    left = {e["app"] for e in kept}
    quitting = {e["app"]: e["pid"] for e in gone if e["launched"] and e["app"] not in left
                and e.get("pid") in pids(APPS[e["app"]]["bundle"])}
    for app in quitting:
        osa(f'tell application id "{APPS[app]["bundle"]}" to quit')
    quits = {app: wait(lambda: pid not in pids(APPS[app]["bundle"]), timeout=10, step=0.5)
             for app, pid in quitting.items()}
    write_owned(kept)
    return gone, quits


def probe():
    return json.loads(tool("probe"))


def rect(d):
    return (d["x"], d["y"], d["x"] + d["w"], d["y"] + d["h"])


def overlap(a, b):
    w = min(a[2], b[2]) - max(a[0], b[0])
    h = min(a[3], b[3]) - max(a[1], b[1])
    return (w, h) if w > 0 and h > 0 else None


def window(window_id, p=None):
    """The probe's window with this CoreGraphics id, or None."""
    return next((w for w in (p or probe())["windows"] if w["id"] == window_id), None)


def frame(window_id, p=None):
    """(x, y, w, h) of the window with this id while it shows, else None."""
    w = window(window_id, p)
    return (w["x"], w["y"], w["w"], w["h"]) if w and w["onscreen"] else None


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


def covers(w, x, y):
    return w["onscreen"] and w["layer"] == 0 and w["x"] <= x < w["x"] + w["w"] and w["y"] <= y < w["y"] + w["h"]


def aside_bare_point(screen):
    """(point, moved, undo): a bare point of `screen` (bare_point), or None.
    When the owner's windows cover the whole display, the shown windows over
    the point 24 pt inside its visible frame's bottom-right corner move left
    by Accessibility until it is bare, on that display, so they keep their
    workspace; a window the smoke did not open is moved, never closed.
    `moved` names them for a label ("" when none moved), and undo() moves
    them back."""
    p = probe()
    point = bare_point(screen, p)
    if point is not None:
        return point, "", lambda: None
    v = next(s for s in p["screens"] if (s["x"], s["y"]) == (screen["x"], screen["y"]))["visible"]
    x, y = v["x"] + v["w"] - 24, v["y"] + v["h"] - 24
    over = [w for w in p["windows"] if covers(w, x, y)]
    for w in over:
        move(w["id"], x - 24 - w["w"], w["y"])
    time.sleep(1.5)

    def undo():
        for w in over:
            move(w["id"], w["x"], w["y"])
        time.sleep(1)
    bare = not any(covers(w, x, y) for w in probe()["windows"])
    moved = ", after moving " + ", ".join(f"{w['owner']} {w['id']}" for w in over) + " aside"
    return ((x, y) if bare else None), moved, undo


def click_bare_desktop(key):
    """Clicks a bare point of the display with this key (aside_bare_point),
    which makes it koko's focused display, then moves back any window moved
    aside for it. (the point clicked or None, the moved windows for a label)."""
    screen = screen_with(key)
    if screen is None:
        return None, ""
    point, moved, undo = aside_bare_point(screen)
    if point is not None:
        click(*point)
        time.sleep(1)
    undo()
    return point, moved


def inside(frame, screen):
    """Whether a frame ({x, y, w, h}, CG coordinates) lies within the screen's frame."""
    return (screen["x"] <= frame["x"] and frame["x"] + frame["w"] <= screen["x"] + screen["w"]
            and screen["y"] <= frame["y"] and frame["y"] + frame["h"] <= screen["y"] + screen["h"])


def menu_click(title):
    return osa(f'{MENU} to click menu bar item 1 of menu bar 2', "delay 0.6",
               f'{MENU} to click menu item "{title}" of menu 1 of menu bar item 1 of menu bar 2')


def rename_title(key):
    """The menu's Rename… title while the display with this key is the
    focused one: it names the workspace that display shows, as
    'Rename “Code”…'."""
    d = snap()
    shown = next(x["active"] for x in d["displays"] if x["id"] == key)
    return f'Rename “{next(w["name"] for w in d["workspaces"] if w["id"] == shown)}”…'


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
    # row goes inside an AppleScript string, which a quote would end and a backslash escape.
    if not re.fullmatch(r'[^"\\]*', row):
        raise ValueError(f"a workspace name AppleScript cannot quote: {row!r}")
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
