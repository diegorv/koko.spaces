# Issue 11 build

The original audit documented the arithmetic trap. The resolver and reducer now validate a positive number within the zone count before converting it to an index. The malformed request stays inside the unit test's in-memory decoder and patched Engine.

The Engine test checks ten combinations of five invalid zone numbers and real or dry-run resolution. Each returns no-such-zone with the available choices and preserves state, runtime and settings writes, and window calls. Existing resolver and seat tests cover lookup precedence, inactive variants and successful requests. All 227 tests in the three targeted suites passed. After the fix, the coordinator independently checked the committed tests against the previous arithmetic in a disposable snapshot. The old implementation failed, and all 94 Engine request tests passed after restoring the corrected arithmetic.
