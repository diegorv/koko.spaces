# Issue 14 build

Regression commit 0181950 held the first Terminal window's native call while a restore waited for its second window. A later Shift move, resize or crossing accepted a free placement for the second window. Releasing the first call during the blocked state write let the obsolete restore execute. The red run also exposed a fixture assertion that observed another app's independent lane. The final test scopes that assertion to Terminal.

The pointer rule identifies an accepted free placement to the Engine. Before persistence the dispatcher drops the matching queued move and timestamps the placement so a scan taken while that move was pending cannot undo it later. The current operation, unrelated moves and pending focus keep their ordering. Controls cover a click that leaves a waiting move intact, a move already started and a bar correction dispatched after persistence. Physical frames and placements survive another observation and a switch away and back.

The final six relevant Core and Engine suites passed 202 tests. Owner E2E sign-off uses zones-01, zones-02 and displays-01.
