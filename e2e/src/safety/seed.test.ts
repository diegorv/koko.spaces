import { describe, expect, test } from "bun:test";
import { seedSettings } from "./seed";

const three = [
  { name: "e2e Dev ↕", zones: [{ x: 0, y: 0, w: 0.5, h: 1 }, { x: 0.5, y: 0, w: 0.5, h: 1 }], accordions: [{ zone: 2, direction: "vertical" }] },
  { name: "e2e Full ↔", zones: [{ x: 0, y: 0, w: 1, h: 1 }], accordions: [{ zone: 1, direction: "horizontal" }] },
  {
    name: "e2e Priority 1↔",
    zones: [{ x: 0, y: 0, w: 0.6, h: 1 }, { x: 0.6, y: 0, w: 0.4, h: 0.5 }, { x: 0.6, y: 0.5, w: 0.4, h: 0.5 }],
    accordions: [{ zone: 1, direction: "horizontal" }],
  },
];

describe("seed", () => {
  test("the seed copies barTopInset and focusBorderColor from the owner's settings and adds the three e2e templates, and nothing else", () => {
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
    const { settings, seed } = seedSettings(owner);
    expect(settings).toEqual({ schemaVersion: 1, barTopInset: 54, focusBorderColor: "#FF8800", templates: three });
    expect(Object.keys(settings)).toEqual(["schemaVersion", "barTopInset", "focusBorderColor", "templates"]);
    expect(seed).toEqual({ barTopInset: 54, focusBorderColor: "#FF8800" });
  });

  test("a missing owner inset is seeded as 0 and a missing border colour is left out", () => {
    for (const owner of [null, {}, { barTopInset: "54", focusBorderColor: 3 }, "not an object"]) {
      const { settings, seed } = seedSettings(owner);
      expect(settings).toEqual({ schemaVersion: 1, barTopInset: 0, templates: three });
      expect("focusBorderColor" in settings).toBe(false);
      expect(seed).toEqual({ barTopInset: 0, focusBorderColor: null });
    }
  });

  test("the template list is a parameter", () => {
    const one = [{ name: "e2e X", zones: [{ x: 0, y: 0, w: 1, h: 1 }], accordions: [] }];
    expect(seedSettings({ barTopInset: 54 }, one).settings.templates).toEqual(one);
  });
});
