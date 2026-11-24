import { describe, expect, test } from "bun:test";
import { readFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { EXIT_OF } from "../drivers/koko";
import { eventFixtures } from "./events";
import { replyFixtures } from "./koko-replies";
import { stateFixtures, type SwiftFixture } from "./koko-state";

const repoRoot = resolve(import.meta.dir, "../../..");
const swift = (file: string): string => readFileSync(join(repoRoot, file), "utf8");
const bare = (s: string): string => s.replace(/\s+/g, "");

/** What is wrong with `f` against the merged Swift, or nothing. */
function problems(f: SwiftFixture): string[] {
  const text = swift(f.file);
  const out: string[] = [];
  // A test is named in backticks; a fixture built from a source file names the source text instead.
  const named = f.file.startsWith("Tests/") ? text.includes(`\`${f.test}\``) : text.includes(f.test);
  if (!named) out.push(`${f.file} has no ${f.file.startsWith("Tests/") ? "test" : "text"} ${f.test}`);
  if (f.literal && !bare(text).includes(bare(f.text))) out.push(`${f.file} \`${f.test}\` no longer writes ${f.text.slice(0, 80)}…`);
  return out;
}

describe("fixtures", () => {
  test("every fixture names a Swift test that still exists and, where the Swift test writes it literally, still contains it", () => {
    const all = [...stateFixtures, ...replyFixtures, ...eventFixtures];
    expect(all.length).toBeGreaterThan(30);
    expect(all.flatMap(problems)).toEqual([]);
    // The check bites: a changed literal or a renamed test is found.
    const [first] = stateFixtures;
    if (first === undefined) throw new Error("no fixture");
    expect(problems({ ...first, text: first.text.replace("68444:13", "68444:99") })).toHaveLength(1);
    expect(problems({ ...first, test: "a test nobody wrote" })).toHaveLength(1);
  });

  test("the driver's error codes are CommandErrorCode's raw values and the client's own", () => {
    const source = swift("Sources/KokoCore/Command/CommandErrorCode.swift");
    const raw = [...source.matchAll(/^\s*case (\w+)(?: = "(\w+)")?$/gm)].map((m) => m[2] ?? m[1]);
    const client = ["usage", "not_running", "not_responding", "protocol_mismatch", "path_too_long"];
    expect(raw).toContain("protocol_mismatch");
    expect(new Set(Object.keys(EXIT_OF))).toEqual(new Set([...raw, ...client] as string[]));
  });
});
