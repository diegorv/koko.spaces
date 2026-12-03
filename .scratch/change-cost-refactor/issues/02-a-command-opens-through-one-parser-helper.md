# 02: A command opens through one parser helper, and every usage line, error and help scope stays the same

**Status:** ready-for-agent
**Blocked by:** none

**What to build:** The CLI parser gets one helper for the opening that 22 commands repeat: the help check, the refusal of `--display` where the command has it, the read of the mutation flags and the operand count with its two messages. Each of those commands calls it and keeps only what is its own. `koko` answers every command line exactly as before.

Source: [spec](../spec.md), M1. Discovery: [work/02/discovery.md](../work/02/discovery.md), with the list of the 22 commands, the six that do not fit and the helper's proposed signature.
Decisions:
- One helper with parameters, no table and no registry of closures. Checks that belong to one command stay written in that command's function.
- The helper takes the scope of the help check (anywhere in the arguments, or only before `--`) and whether the command refuses `--display`. Both scopes stay: eleven commands use each.
- The six commands that do not fit the shape (`rules`, `log`, `prefer`, `profile`, `arrangement`, `display-rule`) are left as they are. Making them fit would bend the helper.
- The read of `--if-rev` into each request stays where it is, in the request's construction.

## Problem and evidence

At eb97bf0a the parser has 28 parse functions. The spec counted 27 copies of a 12-line opening; 22 have the whole opening and fit one helper. The order inside it is fixed: help, the `--display` refusal, the flag read, the operand count. Ten of the 22 refuse `--display`, through two different existing helpers.

Tests today do not cover the part most likely to break: no test puts `--help` after `--` for a command of the anywhere scope, one test does for the other scope, and one operand message (`switch takes one workspace`) is spelled out by no test.

## Acceptance criteria

- [ ] **Pinning tests first:** for each of the 22 commands, a test with `--help` after `--` shows which scope the command has, and a test spells out its "needs" and "takes" messages where none does today. They pass at the base, are seen failing on a deliberate swap of the two scopes for one command, and are committed as `test:` before any change to `Sources/`.
- [ ] **One helper:** the 22 commands open through it. None of them repeats the help check, the `--display` refusal, the flag read or the operand count.
- [ ] **Left alone:** the six commands that do not fit, the help text and the command dispatch are unchanged.
- [ ] **Nothing changes:** every existing parser test is unchanged and green.

## Comments

- 2026-12-03: Filed from the spec. No `E2E:` line: the CLI answers the same.
