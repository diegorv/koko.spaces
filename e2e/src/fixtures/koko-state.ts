// `koko state` read models copied from the merged Swift tests (copy, never invent). fixtures.test.ts checks
// that each named test still exists and, where the Swift test writes the JSON literally, still contains it.

/** One copied fixture: the Swift file and test it came from, and whether that test writes `text` literally. */
export type SwiftFixture = { file: string; test: string; literal: boolean; text: string };

/** Tests/KokoCoreTests/ReadModelTests.swift, `a live read model gives source, revision, pid, ready, trust, the focused display, window keys and zone numbers`. */
export const liveArrangementA: SwiftFixture = {
  file: "Tests/KokoCoreTests/ReadModelTests.swift",
  test: "a live read model gives source, revision, pid, ready, trust, the focused display, window keys and zone numbers",
  literal: true,
  text: `{
  "arrangement" : {
    "combination" : "6B1F0C2E-8A3D-4E5F-9B7A-2C4D6E8F0A13#0,D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21#0",
    "profile" : null,
    "saved" : false
  },
  "displays" : [
    {
      "activeWorkspace" : 1,
      "activeWorkspaceNumber" : 1,
      "frame" : {
        "height" : 956,
        "width" : 1470,
        "x" : 0,
        "y" : 0
      },
      "id" : "6B1F0C2E-8A3D-4E5F-9B7A-2C4D6E8F0A13#0",
      "isMain" : true,
      "name" : null,
      "slot" : "unclassified",
      "uuid" : "6B1F0C2E-8A3D-4E5F-9B7A-2C4D6E8F0A13",
      "visibleFrame" : {
        "height" : 857,
        "width" : 1470,
        "x" : 0,
        "y" : 33
      }
    },
    {
      "activeWorkspace" : 2,
      "activeWorkspaceNumber" : 2,
      "frame" : {
        "height" : 1080,
        "width" : 1920,
        "x" : -242,
        "y" : -1080
      },
      "id" : "D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21#0",
      "isMain" : false,
      "name" : null,
      "slot" : "unclassified",
      "uuid" : "D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21",
      "visibleFrame" : {
        "height" : 1050,
        "width" : 1920,
        "x" : -242,
        "y" : -1050
      }
    }
  ],
  "focusedDisplay" : "D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21#0",
  "pid" : 68444,
  "ready" : true,
  "revision" : "68444:13",
  "schemaVersion" : 11,
  "showingAll" : false,
  "source" : "live",
  "trust" : "trusted",
  "workspaces" : [
    {
      "id" : 1,
      "name" : "Code",
      "number" : 1,
      "preferredDisplay" : null,
      "variants" : [
        {
          "active" : true,
          "name" : "Variant 1",
          "number" : 1,
          "zones" : [
            {
              "accordion" : null,
              "apps" : [

              ],
              "height" : 1,
              "number" : 1,
              "width" : 0.5,
              "x" : 0,
              "y" : 0
            },
            {
              "accordion" : null,
              "apps" : [

              ],
              "height" : 1,
              "number" : 2,
              "width" : 0.5,
              "x" : 0.5,
              "y" : 0
            }
          ]
        }
      ],
      "waiting" : [

      ],
      "windows" : [
        {
          "app" : "Terminal",
          "bundleId" : "com.apple.Terminal",
          "display" : "6B1F0C2E-8A3D-4E5F-9B7A-2C4D6E8F0A13#0",
          "key" : 1,
          "leftAlone" : false,
          "pid" : 501,
          "placement" : "zone",
          "title" : "~",
          "visibility" : "shown",
          "windowID" : 11,
          "zone" : 1,
          "zoneNumber" : 1
        }
      ],
      "zones" : [
        {
          "accordion" : null,
          "apps" : [

          ],
          "display" : "6B1F0C2E-8A3D-4E5F-9B7A-2C4D6E8F0A13#0",
          "height" : 1,
          "id" : 1,
          "number" : 1,
          "width" : 0.5,
          "x" : 0,
          "y" : 0
        },
        {
          "accordion" : null,
          "apps" : [

          ],
          "display" : "6B1F0C2E-8A3D-4E5F-9B7A-2C4D6E8F0A13#0",
          "height" : 1,
          "id" : 2,
          "number" : 2,
          "width" : 0.5,
          "x" : 0.5,
          "y" : 0
        }
      ]
    },
    {
      "id" : 2,
      "name" : "Web",
      "number" : 2,
      "preferredDisplay" : null,
      "variants" : [
        {
          "active" : true,
          "name" : "Variant 1",
          "number" : 1,
          "zones" : [

          ]
        }
      ],
      "waiting" : [

      ],
      "windows" : [

      ],
      "zones" : [

      ]
    }
  ]
}`,
};

/** Tests/KokoCoreTests/ReadModelTests.swift, `two displays, a zoned and a free window, an empty and a hidden workspace encode to the exact JSON`. */
export const twoDisplays: SwiftFixture = {
  file: "Tests/KokoCoreTests/ReadModelTests.swift",
  test: "two displays, a zoned and a free window, an empty and a hidden workspace encode to the exact JSON",
  literal: true,
  text: `{
  "arrangement" : null,
  "displays" : [
    {
      "activeWorkspace" : 1,
      "activeWorkspaceNumber" : 1,
      "frame" : {
        "height" : 982,
        "width" : 1512,
        "x" : 0,
        "y" : 0
      },
      "id" : "37D8832A-2D66-02CA-B9F7-8F30A301B230#0",
      "isMain" : true,
      "name" : null,
      "slot" : null,
      "uuid" : "37D8832A-2D66-02CA-B9F7-8F30A301B230",
      "visibleFrame" : {
        "height" : 949,
        "width" : 1512,
        "x" : 0,
        "y" : 33
      }
    },
    {
      "activeWorkspace" : 3,
      "activeWorkspaceNumber" : 2,
      "frame" : {
        "height" : 1440,
        "width" : 2560,
        "x" : 1512,
        "y" : 0
      },
      "id" : "9A1C55E0-4B1F-4C3D-8E2A-7D6B5C4A3B21#0",
      "isMain" : false,
      "name" : null,
      "slot" : null,
      "uuid" : "9A1C55E0-4B1F-4C3D-8E2A-7D6B5C4A3B21",
      "visibleFrame" : {
        "height" : 1415,
        "width" : 2560,
        "x" : 1512,
        "y" : 0
      }
    }
  ],
  "focusedDisplay" : null,
  "pid" : null,
  "ready" : true,
  "revision" : null,
  "schemaVersion" : 11,
  "showingAll" : false,
  "source" : "file",
  "trust" : null,
  "workspaces" : [
    {
      "id" : 1,
      "name" : "Code",
      "number" : 1,
      "preferredDisplay" : null,
      "variants" : [
        {
          "active" : true,
          "name" : "Variant 1",
          "number" : 1,
          "zones" : [
            {
              "accordion" : null,
              "apps" : [

              ],
              "height" : 1,
              "number" : 1,
              "width" : 0.5,
              "x" : 0,
              "y" : 0
            },
            {
              "accordion" : "vertical",
              "apps" : [
                "com.apple.Terminal",
                "com.apple.Notes"
              ],
              "height" : 1,
              "number" : 2,
              "width" : 0.5,
              "x" : 0.5,
              "y" : 0
            }
          ]
        }
      ],
      "waiting" : [

      ],
      "windows" : [
        {
          "app" : "Notes",
          "bundleId" : "com.apple.Notes",
          "display" : "37D8832A-2D66-02CA-B9F7-8F30A301B230#0",
          "key" : 1,
          "leftAlone" : false,
          "pid" : 501,
          "placement" : "free",
          "title" : "Groceries",
          "visibility" : "shown",
          "windowID" : 11,
          "zone" : null,
          "zoneNumber" : null
        },
        {
          "app" : "Terminal",
          "bundleId" : "com.apple.Terminal",
          "display" : "37D8832A-2D66-02CA-B9F7-8F30A301B230#0",
          "key" : 3,
          "leftAlone" : false,
          "pid" : 503,
          "placement" : "zone",
          "title" : "~ — zsh",
          "visibility" : "shown",
          "windowID" : 13,
          "zone" : 2,
          "zoneNumber" : 2
        }
      ],
      "zones" : [
        {
          "accordion" : null,
          "apps" : [

          ],
          "display" : "37D8832A-2D66-02CA-B9F7-8F30A301B230#0",
          "height" : 1,
          "id" : 1,
          "number" : 1,
          "width" : 0.5,
          "x" : 0,
          "y" : 0
        },
        {
          "accordion" : "vertical",
          "apps" : [
            "com.apple.Terminal",
            "com.apple.Notes"
          ],
          "display" : "37D8832A-2D66-02CA-B9F7-8F30A301B230#0",
          "height" : 1,
          "id" : 2,
          "number" : 2,
          "width" : 0.5,
          "x" : 0.5,
          "y" : 0
        }
      ]
    },
    {
      "id" : 3,
      "name" : "Empty",
      "number" : 2,
      "preferredDisplay" : null,
      "variants" : [
        {
          "active" : true,
          "name" : "Variant 1",
          "number" : 1,
          "zones" : [
            {
              "accordion" : null,
              "apps" : [

              ],
              "height" : 1,
              "number" : 1,
              "width" : 1,
              "x" : 0,
              "y" : 0
            }
          ]
        }
      ],
      "waiting" : [

      ],
      "windows" : [

      ],
      "zones" : [
        {
          "accordion" : null,
          "apps" : [

          ],
          "display" : "9A1C55E0-4B1F-4C3D-8E2A-7D6B5C4A3B21#0",
          "height" : 1,
          "id" : 3,
          "number" : 1,
          "width" : 1,
          "x" : 0,
          "y" : 0
        }
      ]
    },
    {
      "id" : 2,
      "name" : "Overflow",
      "number" : null,
      "preferredDisplay" : null,
      "variants" : [
        {
          "active" : true,
          "name" : "Variant 1",
          "number" : 1,
          "zones" : [
            {
              "accordion" : null,
              "apps" : [

              ],
              "height" : 1,
              "number" : 1,
              "width" : 1,
              "x" : 0,
              "y" : 0
            }
          ]
        }
      ],
      "waiting" : [

      ],
      "windows" : [
        {
          "app" : null,
          "bundleId" : "org.example.Unnamed",
          "display" : "9A1C55E0-4B1F-4C3D-8E2A-7D6B5C4A3B21#0",
          "key" : 2,
          "leftAlone" : false,
          "pid" : 502,
          "placement" : "free",
          "title" : null,
          "visibility" : "parked",
          "windowID" : 12,
          "zone" : null,
          "zoneNumber" : null
        }
      ],
      "zones" : [
        {
          "accordion" : null,
          "apps" : [

          ],
          "display" : null,
          "height" : 1,
          "id" : 4,
          "number" : 1,
          "width" : 1,
          "x" : 0,
          "y" : 0
        }
      ]
    }
  ]
}`,
};

/** Tests/KokoCoreTests/ReadModelTests.swift, `show all, left-alone windows and the variants are in the model and in the revision key`. */
export const showAll: SwiftFixture = {
  file: "Tests/KokoCoreTests/ReadModelTests.swift",
  test: "show all, left-alone windows and the variants are in the model and in the revision key",
  literal: true,
  text: `{
  "arrangement" : null,
  "displays" : [
    {
      "activeWorkspace" : 1,
      "activeWorkspaceNumber" : 1,
      "frame" : {
        "height" : 982,
        "width" : 1512,
        "x" : 0,
        "y" : 0
      },
      "id" : "37D8832A-2D66-02CA-B9F7-8F30A301B230#0",
      "isMain" : true,
      "name" : null,
      "slot" : null,
      "uuid" : "37D8832A-2D66-02CA-B9F7-8F30A301B230",
      "visibleFrame" : {
        "height" : 949,
        "width" : 1512,
        "x" : 0,
        "y" : 33
      }
    }
  ],
  "focusedDisplay" : null,
  "pid" : null,
  "ready" : true,
  "revision" : null,
  "schemaVersion" : 11,
  "showingAll" : true,
  "source" : "file",
  "trust" : null,
  "workspaces" : [
    {
      "id" : 1,
      "name" : "Code",
      "number" : 1,
      "preferredDisplay" : null,
      "variants" : [
        {
          "active" : false,
          "name" : "Variant 1",
          "number" : 1,
          "zones" : [
            {
              "accordion" : null,
              "apps" : [

              ],
              "height" : 1,
              "number" : 1,
              "width" : 0.5,
              "x" : 0,
              "y" : 0
            },
            {
              "accordion" : null,
              "apps" : [

              ],
              "height" : 1,
              "number" : 2,
              "width" : 0.5,
              "x" : 0.5,
              "y" : 0
            }
          ]
        },
        {
          "active" : true,
          "name" : "Wide",
          "number" : 2,
          "zones" : [
            {
              "accordion" : null,
              "apps" : [

              ],
              "height" : 1,
              "number" : 1,
              "width" : 1,
              "x" : 0,
              "y" : 0
            }
          ]
        }
      ],
      "waiting" : [

      ],
      "windows" : [
        {
          "app" : "Terminal",
          "bundleId" : "com.apple.Terminal",
          "display" : "37D8832A-2D66-02CA-B9F7-8F30A301B230#0",
          "key" : 1,
          "leftAlone" : true,
          "pid" : 501,
          "placement" : "free",
          "title" : "~",
          "visibility" : "shown",
          "windowID" : 11,
          "zone" : null,
          "zoneNumber" : null
        }
      ],
      "zones" : [
        {
          "accordion" : null,
          "apps" : [

          ],
          "display" : "37D8832A-2D66-02CA-B9F7-8F30A301B230#0",
          "height" : 1,
          "id" : 3,
          "number" : 1,
          "width" : 1,
          "x" : 0,
          "y" : 0
        }
      ]
    }
  ]
}`,
};

/** Tests/KokoCoreTests/ReadModelTests.swift, `each variant lists its zones and seated apps for the current display configuration, and none for a variant with no layout there`. */
export const variants: SwiftFixture = {
  file: "Tests/KokoCoreTests/ReadModelTests.swift",
  test: "each variant lists its zones and seated apps for the current display configuration, and none for a variant with no layout there",
  literal: true,
  text: `[
  {
    "active" : true,
    "name" : "Variant 1",
    "number" : 1,
    "zones" : [
      {
        "accordion" : null,
        "apps" : [

        ],
        "height" : 1,
        "number" : 1,
        "width" : 0.5,
        "x" : 0,
        "y" : 0
      },
      {
        "accordion" : null,
        "apps" : [

        ],
        "height" : 1,
        "number" : 2,
        "width" : 0.5,
        "x" : 0.5,
        "y" : 0
      }
    ]
  },
  {
    "active" : false,
    "name" : "Wide",
    "number" : 2,
    "zones" : [
      {
        "accordion" : null,
        "apps" : [
          "com.apple.Terminal"
        ],
        "height" : 1,
        "number" : 1,
        "width" : 1,
        "x" : 0,
        "y" : 0
      }
    ]
  },
  {
    "active" : false,
    "name" : "Elsewhere",
    "number" : 3,
    "zones" : [

    ]
  }
]`,
};

/** Tests/KokoCoreTests/ReadModelTests.swift, `each window carries its CoreGraphics window id and pid, from both sources, outside the revision key`. */
export const windowBinding: SwiftFixture = {
  file: "Tests/KokoCoreTests/ReadModelTests.swift",
  test: "each window carries its CoreGraphics window id and pid, from both sources, outside the revision key",
  literal: true,
  text: `[
  {
    "app" : "Terminal",
    "bundleId" : "com.apple.Terminal",
    "display" : "6B1F0C2E-8A3D-4E5F-9B7A-2C4D6E8F0A13#0",
    "key" : 1,
    "leftAlone" : false,
    "pid" : 4242,
    "placement" : "zone",
    "title" : "~",
    "visibility" : "shown",
    "windowID" : 77,
    "zone" : 1,
    "zoneNumber" : 1
  }
]`,
};

/**
 * Tests/KokoCoreTests/ReadModelTests.swift, `a read model from the file has source file and null revision, pid, trust and focused display`.
 * Built: that test encodes `arrangementAState` with no live inputs and checks only substrings, so this is
 * `liveArrangementA` with the live-only keys as the file gives them.
 */
export const fileArrangementA: SwiftFixture = {
  file: "Tests/KokoCoreTests/ReadModelTests.swift",
  test: "a read model from the file has source file and null revision, pid, trust and focused display",
  literal: false,
  text: liveArrangementA.text
    .replace(/"arrangement" : \{[^}]*\}/, '"arrangement" : null')
    .replace('"focusedDisplay" : "D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21#0"', '"focusedDisplay" : null')
    .replace('"pid" : 68444', '"pid" : null')
    .replace('"revision" : "68444:13"', '"revision" : null')
    .replace('"source" : "live"', '"source" : "file"')
    .replace('"trust" : "trusted"', '"trust" : null'),
};

export const stateFixtures = [liveArrangementA, fileArrangementA, twoDisplays, showAll, variants, windowBinding];
