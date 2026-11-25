VERDICT: APPROVED

## Acceptance criteria

The Issue file has no `- [ ]` checklist, so there are no checklist lines to mark (see finding 4). Its three numbered "Change" items act as the criteria and are checked in the next section.

## Change items checked

1. **Two consecutive polls**: met.
   - `e2e/src/safety/owner.ts:72-99`: `seen()` keeps `previousLatest` (the latest moment the previous read's input can have happened) and `first`, the pending poll.
     - A poll aborts only when it reads owner input (`isOwnerInput`, unchanged), its earliest bound is later than the previous read's latest bound, and `first` is set.
     - `first` is set only by the poll right before. A non-owner poll (the suite's input, in flight, or idle) clears it (`:86-89`), and so does the same input read again (`:92-95`).
     - I checked the bound argument by hand: kh samples HID idle at some moment between `before` and `now`, so for one event read twice, `earliest_2 <= T <= latest_1`. Rounding is monotonic, so the strict `>` never holds for a re-read event.
     - Reading the Issue literally ("each find input newer than the suite's last input, and the second newer than the first") would abort on "A re-read, then B" a minute later. The branch treats a re-read as a quiet poll, which matches the Issue's third test name and the owner's intent. Recorded in discovery.md.
   - The reason names the first poll's input time (`:97`).
   - The three named tests exist in `owner.test.ts`:
     - "a single HID event outside the suite's input does not abort": 20 polls, no abort.
     - "owner input on two consecutive polls aborts, naming the first one's time": 2 reads, 14:30:10.
     - "two stray events separated by a quiet poll do not abort": covers a re-read, a poll with input in flight, and a third event.
     - I traced what happens if a non-owner poll did not clear `first`: event B, then the in-flight poll, then event C would abort, so the third test can fail.
   - Issue 02's tests were changed only to add a second, newer poll, plus `toBe` changed to `toStartWith` where criterion 2 appends numbers. The changed tests are listed in the build report for the PR note.
2. **The watch's numbers in the log**: met.
   - `OwnerPollRecord {watch, hidIdleS, now, suiteEnd, inFlight, ms}` is logged for every poll that reads owner input (`owner.ts:90-91`).
   - `run.ts:187` connects `log` to harness.ndjson.
   - The reason carries both polls' numbers (`owner.ts:30-31,98`). `now` and `suiteEnd` appear as local `HH:MM:SS.mmm` in the reason and as epoch ms in the log line: same values, different notation.
   - Tests: owner.test.ts "a poll that reads owner input logs its numbers, and the abort reason carries the same" checks the exact records and the full reason. run.test.ts "a poll that reads owner input once writes its numbers to harness.ndjson and does not stop the run" checks the line in the real file.
3. **A time on every log line**: met.
   - `run.ts:156` stamps `at: new Date(clock.now() - r.ms).toISOString()` on every record before it waits in `pending` or goes to the file.
   - run.test.ts "every harness.ndjson line carries the wall-clock time of its start" checks the ISO-with-ms format on every line, and checks that the first line (logged before the run folder existed) carries the run start.
   - See finding 2 on a small skew for `proc.run` lines.
- Live re-run of `E2E_LIVE=1 bun run e2e:probe` on the owner's Mac (Issue 07, Part B): not done. This is owner-only (the owner's Mac and hardware) and does not hold back the verdict.

## Checks run in this review

- `bun test src/safety/owner.test.ts src/run.test.ts` (e2e/): exit 0, 28 pass, 0 fail.
- `bun test src/safety src/probe src/report src/drivers/kh.test.ts` (e2e/): exit 0, 127 pass, 1 skip, 0 fail. This covers session, preflight, harness-01, probe and report tests, the other files that use the owner watch, `hidIdleS` or the reason text.
- `bun run typecheck` (e2e/): exit 0.
- `swift build --build-tests && scripts/lint.sh`: exit 0.
- The test verdict rests on `e2e/src/safety/owner.test.ts` and `e2e/src/run.test.ts`, plus the safety, probe, report and `drivers/kh.test.ts` files above.
- The full suite was not run: deliver runs it.
- The runner stopped no command at its bound (no exit 124).
- Scope: the diff touches only the four files the Issue lists, plus `work/26/discovery.md`. No scope creep.

## Findings

1. minor: `e2e/src/safety/owner.ts:137` (with `:74-85`). A session read that throws, such as a `kh session` timeout, is swallowed by `seen().catch(() => null)`, and `first` and `previousLatest` stay as they were. So the poll after a failed read still counts as "in a row" with the poll before the failure: owner input, then a failed read, then newer input aborts on two readings that were not consecutive polls. The risk is low, since it needs two separate events about 1 s apart. Fix: clear `first` when the read fails (catch inside `seen()` around `session.read()`, or reset in the `watch` catch), and add a test with a throwing read between two owner-input polls.
2. minor: `e2e/src/run.ts:155-156` with `e2e/src/core/proc.ts:150-164`. The comment says each record is logged `ms` after it started, but `proc.run` takes `ms` when the child exits and calls `log` only after `await stdout` and `await stderr`. So `at = clock.now() - ms` is later than the call's real start by the time it takes to drain the pipes. This is usually under a millisecond, more with large output such as `kh windows list`. Criterion 3 exists to place a stray event against the calls around it, so the stamp should be exact. Fix: take `at` from the record's own start, either by having proc log `start` or by logging before awaiting the pipes, or reword the comment if the skew is accepted.
3. nit: `.scratch/real-e2e/spec.md:54,126`. The spec's abort rule still reads as one poll ("On owner input mid-run (HID idle time shorter than the suite's own last input)"). The owner's two-consecutive-polls decision from Issue 26 is not reflected there. Fix: add the two-poll rule and the accepted cost (a single click may not stop the run) to the spec.
4. nit: `.scratch/real-e2e/issues/26-the-owner-watch-reads-owner-input-when-nobody-touched-the-mac.md`. The Issue has no `- [ ]` acceptance checklist (its criteria are the numbered "Change" items), so this review marks no checklist lines and deliver's `review-ticks` will tick nothing. The live probe re-run line belongs under `## Manual checks`. Fix: none needed for this branch; future Issues should carry the checklist. Because of this, `relay review-lint` fails on this review (exit 1) with: `relay: no acceptance criteria in .scratch/real-e2e/issues/26-the-owner-watch-reads-owner-input-when-nobody-touched-the-mac.md`.

## Resolution

- Finding 1 (minor): fixed. `seen()` clears `first` when `session.read()` throws, then rethrows, so the polls on either side of a failed read are not in a row. Test: owner.test.ts "a failed session read between two owner-input polls breaks the run of polls" (failed before the fix: aborted on read 3).
- Finding 2 (minor): fixed. `proc.run` logs its record as soon as the child exits, before awaiting stdout and stderr, so `at = now - ms` in run.ts is the call's start. Test: proc.test.ts "run logs its record when the child exits, before the pipes finish draining" (failed before the fix: 10030 for 10000).
- Finding 3 (nit): fixed in `.scratch/real-e2e/spec.md` (the abort rule and the Owner input line now name the two-consecutive-polls rule and its accepted cost).
- not fixed (nit): `.scratch/real-e2e/issues/26-the-owner-watch-reads-owner-input-when-nobody-touched-the-mac.md`. The Issue has no `- [ ]` acceptance checklist (its criteria are the numbered "Change" items), so this review marks no checklist lines and deliver's `review-ticks` will tick nothing. The live probe re-run line belongs under `## Manual checks`. Fix: none needed for this branch; future Issues should carry the checklist.
