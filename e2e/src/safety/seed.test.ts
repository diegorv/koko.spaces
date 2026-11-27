import { describe, expect, test } from "bun:test";
import { SEED_TEMPLATES } from "../../scenarios/fixtures";
import { KOKO_BUILT_IN, seedDrift, seedSettings } from "./seed";

const five = [
  { name: "e2e Dev ↕", zones: [{ x: 0, y: 0, w: 0.5, h: 1 }, { x: 0.5, y: 0, w: 0.5, h: 1 }], accordions: [{ zone: 2, direction: "vertical" }] },
  { name: "e2e Full ↔", zones: [{ x: 0, y: 0, w: 1, h: 1 }], accordions: [{ zone: 1, direction: "horizontal" }] },
  {
    name: "e2e Priority 1↔",
    zones: [{ x: 0, y: 0, w: 0.6, h: 1 }, { x: 0.6, y: 0, w: 0.4, h: 0.5 }, { x: 0.6, y: 0.5, w: 0.4, h: 0.5 }],
    accordions: [{ zone: 1, direction: "horizontal" }],
  },
  {
    name: "e2e Writing",
    zones: [{ x: 0, y: 0, w: 0.6, h: 1 }, { x: 0.6, y: 0, w: 0.4, h: 1 / 3 }, { x: 0.6, y: 1 / 3, w: 0.4, h: 2 / 3 }],
    accordions: [{ zone: 1, direction: "horizontal" }],
  },
  { name: "e2e Dev 47", zones: [{ x: 0, y: 0, w: 0.47, h: 1 }, { x: 0.47, y: 0, w: 0.53, h: 1 }], accordions: [{ zone: 2, direction: "vertical" }] },
];

describe("seed", () => {
  test("the seed copies barTopInset and focusBorderColor from the owner's settings and adds SEED_TEMPLATES, the five e2e templates, and nothing else", () => {
    const owner = {
      schemaVersion: 1,
      barTopInset: 54,
      focusBorderColor: "#FF8800",
      focusBorderWidth: 4,
      accordionPadding: 12,
      templates: [{ name: "Mine", zones: [] }],
      hotkeys: { switchModifiers: ["option"] },
      variants: { "1": [] },
      appRules: [{ app: "com.microsoft.VSCode", workspace: 3 }],
      preferredDisplays: { "3": "x#1" },
    };
    const { settings, seed } = seedSettings(owner, SEED_TEMPLATES);
    expect(settings).toEqual({ schemaVersion: 1, barTopInset: 54, focusBorderColor: "#FF8800", templates: five });
    expect(Object.keys(settings)).toEqual(["schemaVersion", "barTopInset", "focusBorderColor", "templates"]);
    expect(seed).toEqual({ barTopInset: 54, focusBorderColor: "#FF8800" });
  });

  test("a missing owner inset is seeded as 0 and a missing border colour is left out", () => {
    for (const owner of [null, {}, { barTopInset: "54", focusBorderColor: 3 }, "not an object"]) {
      const { settings, seed } = seedSettings(owner, SEED_TEMPLATES);
      expect(settings).toEqual({ schemaVersion: 1, barTopInset: 0, templates: five });
      expect("focusBorderColor" in settings).toBe(false);
      expect(seed).toEqual({ barTopInset: 0, focusBorderColor: null });
    }
  });

  test("seedDrift accepts koko's re-encoded file: added keys at their built-in values, variants, the colour in another case", () => {
    const { settings } = seedSettings({ barTopInset: 54, focusBorderColor: "#ff8800" }, SEED_TEMPLATES);
    const rewritten = { ...JSON.parse(JSON.stringify(settings)), ...KOKO_BUILT_IN, focusBorderColor: "#FF8800", variants: { "1": [{ name: "Variant 1" }] } };
    expect(seedDrift(settings, rewritten)).toEqual([]);
  });

  test("seedDrift names a changed seeded value and an added key that is not koko's built-in", () => {
    const { settings } = seedSettings({ barTopInset: 54 }, SEED_TEMPLATES);
    const hotkeys = { ...KOKO_BUILT_IN.hotkeys, cycle: { key: "X", modifiers: ["control", "option", "command"] } };
    const rewritten = { ...settings, ...KOKO_BUILT_IN, barTopInset: 0, accordionPadding: 12, hotkeys, focusBorderColor: "#FF0000" };
    expect(seedDrift(settings, rewritten)).toEqual([
      "barTopInset is 0, seeded 54",
      "koko added accordionPadding 12, not its built-in 30",
      `koko added hotkeys ${JSON.stringify(hotkeys)}, not its built-in ${JSON.stringify(KOKO_BUILT_IN.hotkeys)}`,
      'koko added focusBorderColor "#FF0000"',
    ]);
  });

  test("the current mirror receipt is metadata, while changed preferences and unknown keys still drift", () => {
    const { settings } = seedSettings({ barTopInset: 54 }, []);
    for (const receipt of ["FCF586A6-DDDC-4EA8-814F-1BC1CDB1B774", "fcf586a6-dddc-4ea8-814f-1bc1cdb1b774"]) {
      const rewritten = { ...settings, variantMirrorReceipt: receipt };
      expect(seedDrift(settings, rewritten)).toEqual([]);
      expect(seedDrift(settings, { ...rewritten, barTopInset: 0, unexpected: true })).toEqual([
        "barTopInset is 0, seeded 54", "koko added unexpected true",
      ]);
    }
    for (const receipt of [null, 3, {}, "", "invalid", "FCF586A6-DDDC-4EA8-814F-1BC1CDB1B774\n"]) {
      expect(seedDrift(settings, { ...settings, variantMirrorReceipt: receipt })[0]).toContain("variantMirrorReceipt");
    }
  });

  test("the template list is a parameter", () => {
    const one = [{ name: "e2e X", zones: [{ x: 0, y: 0, w: 1, h: 1 }], accordions: [] }];
    expect(seedSettings({ barTopInset: 54 }, one).settings.templates).toEqual(one);
  });
});
