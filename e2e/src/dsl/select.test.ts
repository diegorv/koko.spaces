import { describe, expect, test } from "bun:test";
import { after, fresh, nothing, pass, scenario, type Scenario } from "./scenario";
import { listLines, select } from "./select";

const holds = async () => pass({ expected: "", actual: "", seenBy: "" });

function sc(id: string, tags: string[], start: Scenario["start"] = nothing()): Scenario {
  return scenario({
    id,
    title: `Title of ${id}`,
    story: "s",
    catches: "c",
    tags,
    start,
    mayMove: [],
    context: () => ({}),
    steps: [],
    never: [],
    leaves: "l",
  });
}

const all = [
  sc("day-02", ["day", "drag"], after("day-01", { holds, build: async () => {} })),
  sc("zones-01", ["zones", "drag"]),
  sc("day-01", ["day"], fresh()),
  sc("build-01", ["build", "quick"]),
];
const ids = (s: Scenario[]) => s.map((x) => x.id);

describe("select", () => {
  test("--only takes globs on ids, --tag keeps scenarios with any given tag, and both together keep the intersection", () => {
    expect(ids(select(all, { only: [], tags: [] }))).toEqual(["build-01", "day-01", "day-02", "zones-01"]);
    expect(ids(select(all, { only: ["day-*"], tags: [] }))).toEqual(["day-01", "day-02"]);
    expect(ids(select(all, { only: ["day-01", "zones-*"], tags: [] }))).toEqual(["day-01", "zones-01"]);
    expect(ids(select(all, { only: ["*-01"], tags: [] }))).toEqual(["build-01", "day-01", "zones-01"]);
    expect(ids(select(all, { only: ["day"], tags: [] }))).toEqual([]);
    expect(ids(select(all, { only: [], tags: ["drag", "quick"] }))).toEqual(["build-01", "day-02", "zones-01"]);
    expect(ids(select(all, { only: ["day-*"], tags: ["drag"] }))).toEqual(["day-02"]);
  });

  test("a scenario runs after the one it carries from, otherwise in id order", () => {
    const chained = [
      sc("a-01", [], after("b-01", { holds, build: async () => {} })),
      sc("a-02", []),
      sc("b-01", []),
      sc("b-02", []),
    ];
    expect(ids(select(chained, { only: [], tags: [] }))).toEqual(["a-02", "b-01", "a-01", "b-02"]);
    expect(ids(select(chained, { only: ["a-*"], tags: [] }))).toEqual(["a-01", "a-02"]);
  });

  test("--list prints one tab-separated line per selected scenario in run order", () => {
    expect(listLines(select(all, { only: ["day-*", "build-*"], tags: [] }))).toEqual([
      "build-01\tTitle of build-01\ttags: build,quick\tstart: nothing",
      "day-01\tTitle of day-01\ttags: day\tstart: fresh",
      "day-02\tTitle of day-02\ttags: day,drag\tstart: after day-01",
    ]);
  });
});
