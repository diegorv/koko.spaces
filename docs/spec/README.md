# As-built spec

What koko.spaces does today, read from the source code and the tests on `main`. Each file describes one capability from the user's side: the behaviors that are covered, what is not covered, the fixed values, and where the code differs from the Issue that asked for it.

This spec describes the code. It is not a plan: nothing from MVP 02 onward is described here, even where the glossary already names it.

## How to read a behavior

Every behavior carries tags on its first line.

Kind:

- `core`: the everyday path a user takes.
- `corner case`: an unusual situation the code handles on purpose.
- `safety`: protection against losing a window or losing state.

Evidence:

- `tested`: a unit or engine test exercises it. The test is named under the behavior.
- `untested`: only the code shows it; no test was found.
- `hand-checked`: a hand check on the real Mac is recorded in an Issue or a ledger.

Displays:

- `multi-display`: the behavior depends on more than one display being connected. See each file's "Multiple displays" section for what has and has not been checked.

Each behavior ends with an evidence line (`file:line` and test names), so any claim can be checked against the code.

## Sections in each file

- **Behaviors**: what happens when the user does something, or when macOS does something.
- **Not covered**: what a user could reasonably expect that the app does not do, and what happens instead.
- **Multiple displays**: what the code does with more than one display, which tests use more than one display, and whether a hand check on real multiple displays is recorded.
- **Fixed values**: hard-coded timings, limits and defaults.
- **Divergences**: where a resolved Issue, an ADR or the glossary says one thing and the code does another.
- **Open points**: questions the code alone could not settle.

## Capabilities

<!-- capability table -->
