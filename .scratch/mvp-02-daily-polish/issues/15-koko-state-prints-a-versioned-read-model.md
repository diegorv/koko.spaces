# 15: koko state prints a versioned read model

**What to build:** A `koko` command-line tool with one subcommand, `koko state`, that prints the desk as JSON for agents and scripts: `schemaVersion`, the active workspace, and per workspace its number, name, windows (app name, bundle id, title), zones and each window's placement (zone or free). It reads `state.json`; koko does not need to be running and no socket is involved. It never prints `state.json` itself: the output is its own versioned shape, so the runtime state can change without breaking readers.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

**Notes:**

- The projection is a pure function in KokoCore from the runtime state, like the bar's snapshot, pinned by an exact-JSON test. The bar snapshot stays as it is.
- A new executable product in the package, thin: read the file, decode with the runtime state's codec (including migrations), project, print. A missing or undecodable file exits non-zero with a message on stderr; never write anything.
- Where the binary is installed (inside the app bundle and linked onto the PATH, or built by `swift build`) is part of this Issue; `scripts/install.sh` is the place to wire it.
- The data may lag the live desk by one debounced write; say so in the command's help.

- [ ] Test first (SW-20): the projection's exact JSON for a state with two workspaces, a zoned and a free window, and an empty workspace.
- [ ] `koko state` prints it from the real `state.json`; a missing file exits non-zero.
- [ ] The typecheck check and the full suite pass.
