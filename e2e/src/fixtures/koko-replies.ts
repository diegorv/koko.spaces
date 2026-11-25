// koko's reply lines and exit table, copied from the merged Swift tests (copy, never invent).
// fixtures.test.ts checks each named test still exists and, where it writes the line literally, still holds it.
import type { SwiftFixture } from "./koko-state";

const replyTests = "Tests/KokoCoreTests/CommandReplyTests.swift";
const commandTests = "Tests/KokoCoreTests/KokoCommandTests.swift";

/** Tests/KokoCoreTests/CommandReplyTests.swift, `a ping reply encodes as one sorted line`. */
export const pingLine: SwiftFixture = {
  file: replyTests,
  test: "a ping reply encodes as one sorted line",
  literal: true,
  text: '{"app":"0.4.0 (57)","ok":true,"pid":68444,"protocol":1,"ready":true,"revision":"68444:13","trust":"trusted"}',
};

/** Tests/KokoCoreTests/CommandReplyTests.swift, `an error reply encodes with its code, message and choices`. */
export const errorLine: SwiftFixture = {
  file: replyTests,
  test: "an error reply encodes with its code, message and choices",
  literal: true,
  text: '{"app":"0.4.0 (57)","error":{"choices":["1","id:9"],"code":"protocol_mismatch","message":"No workspace 7"},"ok":false,"protocol":1}',
};

/** Tests/KokoCoreTests/CommandReplyTests.swift, `a mutation reply encodes every key, null included, as one sorted line`. */
export const mutationLine: SwiftFixture = {
  file: replyTests,
  test: "a mutation reply encodes every key, null included, as one sorted line",
  literal: true,
  text: '{"acted":{},"app":"0.4.0 (57)","changed":true,"display":"37D8832A-2D66-02CA-B9F7-8F30A301B230#0","dryRun":false,"ended":[],"focusOnly":false,"messages":[],"ok":true,"protocol":1,"revision":"68444:13","workspace":null}',
};

/** Tests/KokoCoreTests/CommandReplyTests.swift, `acted names the workspace, window and variant with sorted keys, a missing number as null`. */
export const actedLine: SwiftFixture = {
  file: replyTests,
  test: "acted names the workspace, window and variant with sorted keys, a missing number as null",
  literal: true,
  text: '{"acted":{"variant":{"name":"Wide","number":2},"window":{"app":"com.apple.Terminal","key":57},"workspace":{"id":10,"name":"Spare","number":null}},"app":"0.4.0 (57)","changed":true,"display":"37D8832A-2D66-02CA-B9F7-8F30A301B230#0","dryRun":true,"ended":[],"focusOnly":false,"messages":[],"ok":true,"protocol":1,"revision":"68444:13","workspace":{"id":10,"name":"Spare","number":null}}',
};

/** Tests/KokoCoreTests/CommandReplyTests.swift, `ended lists the modes in the order the reply gives them, not sorted`. */
export const endedLine: SwiftFixture = {
  file: replyTests,
  test: "ended lists the modes in the order the reply gives them, not sorted",
  literal: true,
  text: '{"acted":{},"app":"0.4.0 (57)","changed":true,"display":"37D8832A-2D66-02CA-B9F7-8F30A301B230#0","dryRun":false,"ended":["showAll","buildMode","namePrompt"],"focusOnly":false,"messages":[],"ok":true,"protocol":1,"revision":"68444:13","workspace":null}',
};

/** Tests/KokoCoreTests/CommandReplyTests.swift, `an Engine's error reply carries the revision`. */
export const engineErrorLine: SwiftFixture = {
  file: replyTests,
  test: "an Engine's error reply carries the revision",
  literal: true,
  text: '{"app":"0.4.0 (57)","error":{"choices":["1","2","3","id:9"],"code":"no_such_workspace","message":"No workspace 7"},"ok":false,"protocol":1,"revision":"68444:12"}',
};

const outputsTest = "success prints nothing, --json prints the reply, an error prints its message on stderr";
/** Built: `KokoCommandTests.clientJSON(code, message)`, the client-decided error JSON of that test's `outputs`. */
const clientJSON = (code: string, message: string): SwiftFixture => ({
  file: commandTests,
  test: outputsTest,
  literal: false,
  text: `{"error":{"choices":[],"code":"${code}","message":"${message}"},"ok":false}`,
});

/** Tests/KokoCoreTests/KokoCommandTests.swift, `success prints nothing, --json prints the reply, an error prints its message on stderr` (built). */
export const clientErrors = {
  notRunning: clientJSON("not_running", "koko is not running"),
  notResponding: clientJSON("not_responding", "koko is not responding"),
  // JSONEncoder escapes a slash; any JSON reader reads it back.
  pathTooLong: clientJSON("path_too_long", "socket path too long: \\/long\\/koko.sock"),
  protocolMismatch: clientJSON("protocol_mismatch", "koko answered in protocol 2"),
  usage: clientJSON("usage", "switch needs a workspace"),
};

/** Tests/KokoCoreTests/KokoCommandTests.swift, `each error code maps to its exit code` (its `specExits`, written as the Swift writes it). */
export const specExits: SwiftFixture = {
  file: commandTests,
  test: "each error code maps to its exit code",
  literal: true,
  text: `"no_such_workspace": 3, "no_such_display": 3, "no_such_zone": 3, "no_such_template": 3,
"no_such_variant": 3, "no_such_window": 3, "ambiguous": 3, "not_trusted": 4, "not_ready": 4, "refused": 4,
"shutting_down": 4, "revision_conflict": 5, "not_running": 69, "not_responding": 69,
"protocol_mismatch": 69,`,
};

/** Tests/KokoCoreTests/KokoCommandTests.swift, `success prints nothing, --json prints the reply, an error prints its message on stderr`: the exits of its usage and path-too-long rows. */
export const clientExits = { usage: 2, path_too_long: 69 } as const;

/** `specExits` plus `clientExits`: the code-to-exit table `EXIT_OF` must equal. */
export function exitTable(): Record<string, number> {
  return { ...(JSON.parse(`{${specExits.text.replace(/,\s*$/, "")}}`) as Record<string, number>), ...clientExits };
}

export const replyFixtures = [pingLine, errorLine, mutationLine, actedLine, endedLine, engineErrorLine, ...Object.values(clientErrors), specExits];
