import { describe, expect, test } from "bun:test";
import { catalogue, planMinutes, profileRows } from "./catalogue";

const plan = (p: "quick" | "day" | "full") => profileRows(p).map((r) => [r.row.id, r.cut]);

describe("catalogue", () => {
  test("the catalogue lists the spec's seventeen scenarios in order with their minutes and profiles", () => {
    expect(catalogue.map((r) => [r.order, r.id, r.min, r.profiles.join(","), r.quickMin ?? null])).toEqual([
      [1, "build-01", 1, "quick,day,full", null],
      [2, "day-01", 6.5, "quick,day,full", 4.5],
      [3, "day-02", 5.5, "day,full", null],
      [4, "zones-01", 3, "full", null],
      [5, "day-03", 5, "day,full", null],
      [6, "day-04", 5, "day,full", null],
      [7, "zones-02", 3, "full", null],
      [8, "presets-01", 3.5, "full", null],
      [9, "presets-02", 2.5, "full", null],
      [10, "presets-03", 3, "full", null],
      [11, "apps-01", 3.5, "full", null],
      [12, "displays-01", 5, "full", null],
      [13, "day-05", 4, "day,full", null],
      [14, "koko-01", 2.5, "quick,day,full", 1.5],
      [15, "settings-01", 2, "full", null],
      [16, "presets-04", 2.5, "full", null],
      [17, "displays-02", 3, "full", null],
    ]);
    expect(catalogue.find((r) => r.id === "day-01")?.title).toBe(
      "Morning: the coding desk on the big screen (Herdr left; GitHub Desktop and VS Code ↕ right); Claude alone on the laptop, then Chrome joins 50/50",
    );
    expect(catalogue.every((r) => r.title.trim() !== "")).toBe(true);
  });

  test("quick is build-01, day-01 to its cut and koko-01 to its cut, 10 minutes with preflight and restore", () => {
    expect(plan("quick")).toEqual([
      ["build-01", null],
      ["day-01", "quick"],
      ["koko-01", "quick"],
    ]);
    expect(planMinutes(profileRows("quick"))).toBe(10);
  });

  test("day is build-01, day-01 to day-05 and koko-01 in catalogue order, 32.5 minutes", () => {
    expect(plan("day")).toEqual(["build-01", "day-01", "day-02", "day-03", "day-04", "day-05", "koko-01"].map((id) => [id, null]));
    expect(planMinutes(profileRows("day"))).toBe(32.5);
  });

  test("full is every catalogue row in order with displays-02 last, 63.5 minutes", () => {
    expect(plan("full")).toEqual(catalogue.map((r) => [r.id, null]));
    expect(plan("full").at(-1)).toEqual(["displays-02", null]);
    expect(planMinutes(profileRows("full"))).toBe(63.5);
  });
});
