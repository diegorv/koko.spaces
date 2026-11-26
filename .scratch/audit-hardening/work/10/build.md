# Issue 10 build

Regression commit 5f60dfa exercised Gather through the reducer and the Engine request path. The four horizontal/vertical, empty/occupied cases produced eight incorrect frame assertions. The fake window system recorded an intermediate frame for the first gathering app.

Gather now transfers all selected members before resolving any of their frames. The existing accordion pass restores the other affected members. The focused Gather, accordion and Engine request suites passed all 124 tests. Owner E2E sign-off uses presets-01.

The source-memory control failed five assertions before the Gather-specific transfer policy. A gathered member leaves its source placements in each arrangement's remembered map. Its return restores inactive variant and disconnected-configuration placements. Send and crossing retain their existing transfer behavior.
