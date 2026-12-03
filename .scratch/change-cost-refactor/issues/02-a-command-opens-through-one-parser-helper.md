# 02: A command opens through one parser helper, and every usage line, error and help scope stays the same

**Status:** ready-for-agent
**Blocked by:** none

**What to build:** The CLI parser gets one helper for the opening that 22 commands repeat: the help check, the refusal of `--display` where the command has it, the read of the mutation flags and the operand count with its needs and takes messages. Each of those commands calls it and keeps only what is its own. `koko` answers every command line exactly as before.

Source: [spec](../spec.md), M1. Discovery: [work/02/discovery.md](../work/02/discovery.md), with the list of the 22 commands, the six that do not fit and the helper's proposed signature.
Decisions:
- One helper with parameters, no table and no registry of closures. Checks that belong to one command stay written in that command's function.
- The helper takes the scope (anywhere in the arguments, or only before `--`) and whether the command refuses `--display`. The help check and the `--display` refusal both look in that scope, help first, and the refusal's text follows the scope as today. Both scopes stay: eleven commands use each.
- The helper adds `--if-rev` to the value flags itself: all 22 list it.
- The six commands that do not fit the shape (`rules`, `log`, `prefer`, `profile`, `arrangement`, `display-rule`) are left as they are. Making them fit would bend the helper.
- The read of `--if-rev` into each request stays where it is, in the request's construction.

## Problem and evidence

At eb97bf0a the parser has 28 parse functions. The spec counted 27 copies of a 12-line opening; 22 have the whole opening and fit one helper. The order inside it is fixed: help, the `--display` refusal, the flag read, the operand count. Ten of the 22 refuse `--display`, through two different existing helpers.

Tests today do not cover the parts most likely to break. No test puts `--help` after `--` for a command of the anywhere scope, and one does for the other scope. No test puts `--display` after `--`, and help before the refusal is pinned for one command only. So a helper that used one scope for both kinds of refusal, or refused before answering help, would pass every existing test while `koko` answered differently. One operand message (`switch takes one workspace`) is spelled out by no test, and `switch needs a workspace` only by the tests of the `koko` command.

Multiple displays: the refusal of `--display` is a parse rule. Nothing here depends on the display count.

## Acceptance criteria

- [ ] **Pinning tests first, the help scope:** for each of the 22 commands, a test with `--help` after `--` states the exact result: help for the eleven of the anywhere scope, and for the other eleven what the command does with `--help` as an operand (for example `rule-remove -- --help` is the request for an app named `--help`, and `variant-delete -- --help` is `variant-delete needs --yes`). They pass at the base and are seen failing on a deliberate swap of the two scopes for one command.
- [ ] **Pinning tests first, the `--display` refusal:** three rows. `send 3 --window front -- --display` is send's refusal; `template --workspace 2 -- --display` is the template request named `--display`; `template --display main --help` is help. Seen failing when the refusal is checked before help, or in the other scope.
- [ ] **Pinning tests first, the two unpinned messages:** `switch` with no operand and `switch 2 3` give `switch needs a workspace` and `switch takes one workspace: 2 3` in the parser tests, seen failing on a changed word.
- [ ] **All three are committed as `test:`** before any change to `Sources/`.
- [ ] **One helper:** the 22 commands open through it. None of them repeats the help check, the `--display` refusal, the flag read or the operand count. The mutation flags are read by the helper and by `log`, `prefer`, `profile`, `arrangement` and `display-rule` only (6 calls; 27 today), and the two existing `--display` helpers are called only from the new one or are gone.
- [ ] **Left alone:** the six commands that do not fit, the help text and the command dispatch are unchanged.
- [ ] **Nothing changes:** every existing test is unchanged and green, the parser tests and the tests of the `koko` command at least.

## Comments

- 2026-12-03: Filed from the spec. No `E2E:` line: the CLI answers the same. Whichever of Issues 01 and 02 merges second runs `scripts/health.sh` and fills the parser and request rows of the README's measures.
