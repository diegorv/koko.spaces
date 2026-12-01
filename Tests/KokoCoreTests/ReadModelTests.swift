import Foundation
import KokoCore
import Testing

struct ReadModelTests {
    private let main = Fixtures.mainDisplay
    private let side = Fixtures.sideDisplay

    private func appName(_ bundleID: BundleID) -> String? {
        ["com.apple.Terminal": "Terminal", "com.apple.Notes": "Notes"][bundleID.rawValue]
    }

    private func tracked(
        _ key: Int, app: String, title: String?, visibility: Visibility, display: DisplayID
    ) -> TrackedWindow {
        TrackedWindow(
            key: WindowKey(rawValue: key),
            binding: LiveBinding(pid: Int32(500 + key), processStart: 10, windowID: UInt32(10 + key)),
            fingerprint: Fingerprint(app: BundleID(rawValue: app), title: title), display: display,
            visibility: visibility, isLeftAlone: false)
    }

    private func member(_ id: Int, app: String, window: Int) -> (MemberID, Member) {
        (
            MemberID(rawValue: id),
            Member(
                id: MemberID(rawValue: id), app: BundleID(rawValue: app), window: WindowKey(rawValue: window),
                fingerprint: nil)
        )
    }

    /// Two displays showing different workspaces: "Code" on the main
    /// display holds a free Notes window and a zoned Terminal window;
    /// "Empty" on the side display has one zone and no window; the
    /// unnumbered, hidden "Overflow" has one zone and holds a window of an
    /// app whose name is unknown, untitled and parked from the side display.
    private var state: WorkspaceState {
        var state = WorkspaceState()
        state.bootSession = Fixtures.bootSession
        state.displays = [main, side]
        let configuration = state.currentConfiguration
        let shown = Frame(x: 40, y: 60, width: 800, height: 500)
        let shownOnSide = Frame(x: 1552, y: 60, width: 800, height: 500)
        state.windows = Dictionary(
            uniqueKeysWithValues: [
                tracked(
                    1, app: "com.apple.Notes", title: "Groceries", visibility: .shown(frame: shown), display: main.id),
                tracked(
                    2, app: "org.example.Unnamed", title: nil, visibility: .parked(lastShown: shownOnSide),
                    display: side.id),
                tracked(
                    3, app: "com.apple.Terminal", title: "~ — zsh", visibility: .shown(frame: shown), display: main.id),
            ].map { ($0.key, $0) })
        let halves = ZoneLayout(zones: [
            Zone(id: ZoneID(rawValue: 1), rect: ZoneRect(0, 0, 0.5, 1)),
            Zone(id: ZoneID(rawValue: 2), rect: ZoneRect(0.5, 0, 0.5, 1), accordion: .vertical),
        ])
        let full = ZoneLayout(zones: [Zone(id: ZoneID(rawValue: 3), rect: ZoneRect(0, 0, 1, 1))])
        state.workspaces = [
            Workspace(
                id: WorkspaceID(rawValue: 1), number: 1, name: "Code",
                members: Dictionary(
                    uniqueKeysWithValues: [
                        member(3, app: "com.apple.Terminal", window: 3), member(1, app: "com.apple.Notes", window: 1),
                    ]),
                arrangements: [
                    configuration: Arrangement(
                        zoneLayout: halves,
                        placements: [
                            MemberID(rawValue: 1): .free(frame: shown, display: main.id),
                            MemberID(rawValue: 3): .zone(id: ZoneID(rawValue: 2), display: main.id),
                        ],
                        seats: [
                            ZoneID(rawValue: 2): [
                                BundleID(rawValue: "com.apple.Terminal"), BundleID(rawValue: "com.apple.Notes"),
                            ]
                        ])
                ]),
            Workspace(
                id: WorkspaceID(rawValue: 3), number: 2, name: "Empty",
                arrangements: [configuration: Arrangement(zoneLayout: full, placements: [:])]),
            Workspace(
                id: WorkspaceID(rawValue: 2), number: nil, name: "Overflow",
                members: Dictionary(uniqueKeysWithValues: [member(2, app: "org.example.Unnamed", window: 2)]),
                arrangements: [
                    configuration: Arrangement(
                        zoneLayout: ZoneLayout(zones: [Zone(id: ZoneID(rawValue: 4), rect: ZoneRect(0, 0, 1, 1))]),
                        placements: [MemberID(rawValue: 2): .free(frame: shownOnSide, display: side.id)])
                ]),
        ]
        state.desk = Desk(shown: [main.id: WorkspaceID(rawValue: 1), side.id: WorkspaceID(rawValue: 3)], view: .normal)
        return state
    }

    /// Pins the read model's keys and values: a renamed field, a dropped
    /// `null`, or a change in order fails here, and so does a projection of
    /// the main display alone. A zone names the display showing its
    /// workspace, `null` for the hidden one, and lists its seated apps in
    /// seat order, an empty array when it seats none.
    @Test func `two displays, a zoned and a free window, an empty and a hidden workspace encode to the exact JSON`()
        throws
    {
        let state = state
        expectInvariantsHold(state)

        let data = try ReadModel(state: state, appName: appName).encoded()

        #expect(
            String(decoding: data, as: UTF8.self) == """
                {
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
                }
                """)
    }

    /// The key never asks for app names, so no lookup runs on the Engine's loop.
    @Test func `the revision key ignores titles and app names`() {
        let state = state
        var retitled = state
        retitled.windows[WindowKey(rawValue: 1)]?.fingerprint.title = "Shopping"
        retitled.windows[WindowKey(rawValue: 2)]?.fingerprint.title = "Untitled"
        var renamed = state
        renamed.workspaces[0].name = "Work"

        let key = ReadModel.revisionKey(of: state)

        #expect(key.workspaces.flatMap(\.windows).count == 3)
        #expect(key.workspaces.flatMap(\.windows).allSatisfy { $0.app == nil && $0.title == nil })
        #expect(ReadModel.revisionKey(of: retitled) == key)
        #expect(ReadModel.revisionKey(of: renamed) != key)
    }

    @Test func `the state before the first launched event has no displays, encoded as an empty array`() throws {
        // The invariants hold from the first `launched` event on; this state comes before it.
        let data = try ReadModel(state: WorkspaceState(), appName: appName).encoded()

        #expect(
            String(decoding: data, as: UTF8.self) == """
                {
                  "arrangement" : null,
                  "displays" : [

                  ],
                  "focusedDisplay" : null,
                  "pid" : null,
                  "ready" : false,
                  "revision" : null,
                  "schemaVersion" : 11,
                  "showingAll" : false,
                  "source" : "file",
                  "trust" : null,
                  "workspaces" : [

                  ]
                }
                """)
    }

    // MARK: Schema 6

    private let live = ReadModelLiveInputs(revision: "68444:13", pid: 68444, trust: .trusted, displayNames: [:])

    private let halves = ZoneLayout(zones: [
        Zone(id: ZoneID(rawValue: 1), rect: ZoneRect(0, 0, 0.5, 1)),
        Zone(id: ZoneID(rawValue: 2), rect: ZoneRect(0.5, 0, 0.5, 1)),
    ])

    private let full = ZoneLayout(zones: [Zone(id: ZoneID(rawValue: 3), rect: ZoneRect(0, 0, 1, 1))])

    private let shown = Frame(x: 40, y: 60, width: 800, height: 500)

    /// Encodes `value` as `ReadModel.encoded()` does.
    private func json(_ value: some Encodable) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return String(decoding: try encoder.encode(value), as: UTF8.self)
    }

    /// Arrangement A, launched: "Code" on the MacBook holds one titled
    /// Terminal window in the first of two zones, "Web" on the AW2724HF is
    /// empty, and the AW2724HF has focus.
    private var arrangementAState: WorkspaceState {
        var state = WorkspaceState()
        state.bootSession = Fixtures.bootSession
        state.displays = Fixtures.arrangementA
        let configuration = state.currentConfiguration
        let macBook = Fixtures.macBookID
        let window = tracked(
            1, app: "com.apple.Terminal", title: "~", visibility: .shown(frame: shown), display: macBook)
        state.windows = [window.key: window]
        state.workspaces = [
            Workspace(
                id: WorkspaceID(rawValue: 1), number: 1, name: "Code",
                members: Dictionary(uniqueKeysWithValues: [member(1, app: "com.apple.Terminal", window: 1)]),
                arrangements: [
                    configuration: Arrangement(
                        zoneLayout: halves,
                        placements: [MemberID(rawValue: 1): .zone(id: ZoneID(rawValue: 1), display: macBook)])
                ]),
            Workspace(
                id: WorkspaceID(rawValue: 2), number: 2, name: "Web",
                arrangements: [configuration: Arrangement(zoneLayout: nil, placements: [:])]),
        ]
        state.desk = Desk(
            shown: [macBook: WorkspaceID(rawValue: 1), Fixtures.externalID: WorkspaceID(rawValue: 2)], view: .normal)
        state.focusedDisplay = Fixtures.externalID
        return state
    }

    /// One display showing "Code", whose Terminal window is free and left
    /// alone, arranged by `variants` with the one at `active` in use.
    private func variantState(_ variants: [Variant], active: Int, leftAlone: Bool = true) -> WorkspaceState {
        var state = WorkspaceState()
        state.bootSession = Fixtures.bootSession
        state.displays = [main]
        var window = tracked(
            1, app: "com.apple.Terminal", title: "~", visibility: .shown(frame: shown), display: main.id)
        window.isLeftAlone = leftAlone
        state.windows = [window.key: window]
        var workspace = Workspace(
            id: WorkspaceID(rawValue: 1), number: 1, name: "Code",
            members: Dictionary(uniqueKeysWithValues: [member(1, app: "com.apple.Terminal", window: 1)]),
            arrangements: [:])
        workspace.variants = variants
        workspace.activeVariant = active
        state.workspaces = [workspace]
        state.desk = Desk(shown: [main.id: WorkspaceID(rawValue: 1)], view: .normal)
        return state
    }

    /// An arrangement for the one-display configuration of `variantState`
    /// that keeps its Terminal window free.
    private func freeTerminal(_ layout: ZoneLayout, seats: [ZoneID: [BundleID]] = [:]) -> [DisplayConfigurationID:
        Arrangement]
    {
        [
            DisplayConfigurationID(displays: [main.id]): Arrangement(
                zoneLayout: layout, placements: [MemberID(rawValue: 1): .free(frame: shown, display: main.id)],
                seats: seats)
        ]
    }

    @Test
    func
        `a live read model gives source, revision, pid, ready, trust, the focused display, window keys and zone numbers`()
        throws
    {
        let state = arrangementAState
        expectInvariantsHold(state)

        let data = try ReadModel(state: state, appName: appName, live: live).encoded()

        #expect(
            String(decoding: data, as: UTF8.self) == """
                {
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
                }
                """)
    }

    /// A decoded `state.json` has no focus, so the focus set here is what
    /// would leak if the file model read `targetDisplay`.
    @Test func `a read model from the file has source file and null revision, pid, trust and focused display`()
        throws
    {
        let state = arrangementAState
        #expect(state.focusedDisplay == Fixtures.externalID)

        let text = String(decoding: try ReadModel(state: state, appName: appName).encoded(), as: UTF8.self)

        #expect(text.contains(#""source" : "file""#))
        for key in ["revision", "pid", "trust", "focusedDisplay"] {
            #expect(text.contains("\"\(key)\" : null,"))
        }
        #expect(text.contains(#""ready" : true"#))
    }

    @Test func `show all, left-alone windows and the variants are in the model and in the revision key`() throws {
        let before = variantState(
            [
                Variant(name: "Variant 1", arrangements: freeTerminal(halves)),
                Variant(name: "Wide", arrangements: freeTerminal(full)),
            ],
            active: 1)
        var state = before
        _ = state.handle(.showAll)
        expectInvariantsHold(state)

        let data = try ReadModel(state: state, appName: appName).encoded()

        #expect(
            String(decoding: data, as: UTF8.self) == """
                {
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
                }
                """)
        #expect(ReadModel.revisionKey(of: state) != ReadModel.revisionKey(of: before))

        let twins = variantState(
            [
                Variant(name: "Variant 1", arrangements: freeTerminal(full)),
                Variant(name: "Wide", arrangements: freeTerminal(full)),
            ],
            active: 1)
        var cycled = twins
        _ = cycled.handle(.cycleVariant)
        expectInvariantsHold(cycled)
        #expect(cycled.workspaces[0].activeVariant == 0)
        #expect(cycled.windows == twins.windows)
        #expect(ReadModel.revisionKey(of: cycled) != ReadModel.revisionKey(of: twins))

        var noLongerLeftAlone = before
        noLongerLeftAlone.windows[WindowKey(rawValue: 1)]?.isLeftAlone = false
        #expect(ReadModel.revisionKey(of: noLongerLeftAlone) != ReadModel.revisionKey(of: before))
    }

    @Test
    func
        `each variant lists its zones and seated apps for the current display configuration, and none for a variant with no layout there`()
        throws
    {
        let elsewhere = DisplayConfigurationID(displays: [side.id])
        let terminal = BundleID(rawValue: "com.apple.Terminal")
        let state = variantState(
            [
                Variant(name: "Variant 1", arrangements: freeTerminal(halves)),
                Variant(name: "Wide", arrangements: freeTerminal(full, seats: [ZoneID(rawValue: 3): [terminal]])),
                Variant(name: "Elsewhere", arrangements: [elsewhere: Arrangement(zoneLayout: full, placements: [:])]),
            ], active: 0, leftAlone: false)
        expectInvariantsHold(state)

        let workspace = try #require(ReadModel(state: state, appName: appName).workspaces.first)

        #expect(
            try json(workspace.variants) == """
                [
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
                ]
                """)
        let active = workspace.variants[0].zones
        #expect(active.map(\.number) == workspace.zones.map(\.number))
        #expect(active.map(\.accordion) == workspace.zones.map(\.accordion))
        #expect(active.map(\.apps) == workspace.zones.map(\.apps))
        #expect(
            active.map { [$0.x, $0.y, $0.width, $0.height] }
                == workspace.zones.map { [$0.x, $0.y, $0.width, $0.height] })

        var reseated = state
        reseated.workspaces[0].variants[1].arrangements[state.currentConfiguration]?.seats = [
            ZoneID(rawValue: 3): [BundleID(rawValue: "com.apple.Notes")]
        ]
        expectInvariantsHold(reseated)
        #expect(ReadModel.revisionKey(of: reseated) != ReadModel.revisionKey(of: state))
    }

    @Test func `display names are live and null from the file`() throws {
        let state = arrangementAState
        let named = ReadModelLiveInputs(
            revision: "68444:13", pid: 68444, trust: .trusted,
            displayNames: [Fixtures.macBookID: "Built-in Retina Display"])

        let liveModel = ReadModel(state: state, appName: appName, live: named)
        let fileModel = ReadModel(state: state, appName: appName)

        #expect(liveModel.displays.map(\.name) == ["Built-in Retina Display", nil])
        let text = String(decoding: try liveModel.encoded(), as: UTF8.self)
        #expect(text.contains(#""name" : "Built-in Retina Display","#))
        #expect(text.contains(#""name" : null,"#))
        #expect(fileModel.displays.map(\.name) == [nil, nil])
        #expect(ReadModel.revisionKey(of: state).displays.map(\.name) == [nil, nil])
    }

    @Test func `each display gives its slot or unclassified live, null from the file, and its UUID from both`() throws {
        var state = arrangementAState
        state.displays[0].isBuiltIn = true
        let rule = SlotRule(slot: "externo 01", uuids: [Fixtures.externalID.uuid])
        _ = state.handle(
            .displayProfilesChanged(profiles: [DisplayProfile(name: "trabalho", rules: [rule])], active: "trabalho"))

        let liveModel = ReadModel(state: state, appName: appName, live: live)
        let fileModel = ReadModel(state: state, appName: appName)
        let unruled = ReadModel(state: arrangementAState, appName: appName, live: live)

        #expect(liveModel.displays.map(\.slot) == ["built-in", "externo 01"])
        #expect(unruled.displays.map(\.slot) == ["unclassified", "unclassified"])
        let text = String(decoding: try liveModel.encoded(), as: UTF8.self)
        #expect(text.contains(#""slot" : "externo 01","#))
        #expect(text.contains(#""uuid" : "D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21""#))
        #expect(fileModel.displays.map(\.slot) == [nil, nil])
        #expect(fileModel.displays.map(\.uuid) == [Fixtures.macBookID.uuid, Fixtures.externalID.uuid])
        #expect(ReadModel.revisionKey(of: state) == ReadModel.revisionKey(of: arrangementAState))
    }

    @Test func `the arrangement gives the combination, the active profile and whether it is saved, live only`() throws {
        var state = arrangementAState
        state.displays[0].isBuiltIn = true
        let rule = SlotRule(slot: "externo 01", uuids: [Fixtures.externalID.uuid])
        _ = state.handle(
            .displayProfilesChanged(profiles: [DisplayProfile(name: "trabalho", rules: [rule])], active: "trabalho"))
        let unsaved = state
        _ = state.handle(.saveArrangement(at: Fixtures.savedAt))

        #expect(
            ReadModel(state: unsaved, appName: appName, live: live).arrangement
                == ReadModel.Arrangement(combination: "built-in,externo 01", profile: "trabalho", saved: false))
        #expect(
            ReadModel(state: state, appName: appName, live: live).arrangement
                == ReadModel.Arrangement(combination: "built-in,externo 01", profile: "trabalho", saved: true))
        let text = String(decoding: try ReadModel(state: state, appName: appName, live: live).encoded(), as: UTF8.self)
        #expect(text.contains(#""combination" : "built-in,externo 01","#))
        #expect(ReadModel(state: state, appName: appName).arrangement == nil)
        #expect(ReadModel.revisionKey(of: state) == ReadModel.revisionKey(of: unsaved))
    }

    @Test func `each window carries its CoreGraphics window id and pid, from both sources, outside the revision key`()
        throws
    {
        var state = arrangementAState
        state.windows[WindowKey(rawValue: 1)]?.binding = LiveBinding(pid: 4242, processStart: 10, windowID: 77)
        let expected = """
            [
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
            ]
            """

        let liveWindows = ReadModel(state: state, appName: appName, live: live).workspaces[0].windows
        let fileWindows = ReadModel(state: state, appName: appName).workspaces[0].windows

        #expect(try json(liveWindows) == expected)
        #expect(try json(fileWindows) == expected)
        var swapped = state
        swapped.windows[WindowKey(rawValue: 1)]?.binding.windowID = 78
        #expect(ReadModel.revisionKey(of: swapped) == ReadModel.revisionKey(of: state))
    }

    /// Zone ids are minted by every template apply, so they are not selectors: the number is.
    @Test func `zones carry their 1-based number in layout order`() throws {
        let shuffled = ZoneLayout(zones: [
            Zone(id: ZoneID(rawValue: 7), rect: ZoneRect(0, 0, 0.25, 1)),
            Zone(id: ZoneID(rawValue: 3), rect: ZoneRect(0.25, 0, 0.5, 1)),
            Zone(id: ZoneID(rawValue: 5), rect: ZoneRect(0.75, 0, 0.25, 1)),
        ])
        let state = variantState([Variant(name: "Variant 1", arrangements: freeTerminal(shuffled))], active: 0)
        expectInvariantsHold(state)

        let workspace = try #require(ReadModel(state: state, appName: appName).workspaces.first)

        #expect(workspace.zones.map(\.id) == [7, 3, 5])
        #expect(workspace.zones.map(\.number) == [1, 2, 3])
        #expect(workspace.variants[0].zones.map(\.number) == [1, 2, 3])
    }

    @Test func `each display gives the number of the workspace it shows next to its id`() {
        var unnumbered = state
        unnumbered.desk.shown[side.id] = WorkspaceID(rawValue: 2)

        #expect(
            ReadModel(state: state, appName: appName).displays.map { [$0.activeWorkspace, $0.activeWorkspaceNumber] }
                == [[1, 1], [3, 2]])
        #expect(
            ReadModel(state: unnumbered, appName: appName).displays.map {
                [$0.activeWorkspace, $0.activeWorkspaceNumber]
            } == [[1, 1], [2, nil]])
    }

    /// A zone's number is its place in the layout: the id a template mints
    /// may be any number, and a free window has no zone at all.
    @Test func `a window's zone number is its place in the layout, and a free window has none`() throws {
        #expect(
            ReadModel(state: state, appName: appName).workspaces[0].windows.map(\.zoneNumber) == [nil, 2])

        let zoned = ZoneLayout(zones: [
            Zone(id: ZoneID(rawValue: 9), rect: ZoneRect(0, 0, 0.5, 1)),
            Zone(id: ZoneID(rawValue: 5), rect: ZoneRect(0.5, 0, 0.5, 1)),
        ])
        let arrangement = Arrangement(
            zoneLayout: zoned, placements: [MemberID(rawValue: 1): .zone(id: ZoneID(rawValue: 5), display: main.id)])
        let zonedState = variantState(
            [Variant(name: "Variant 1", arrangements: [DisplayConfigurationID(displays: [main.id]): arrangement])],
            active: 0)
        expectInvariantsHold(zonedState)

        let workspace = try #require(ReadModel(state: zonedState, appName: appName).workspaces.first)

        #expect(workspace.windows.map { [$0.zone, $0.zoneNumber] } == [[5, 2]])
    }

    @Test func `a window of a hidden workspace is parked and a window on screen is shown`() {
        let model = ReadModel(state: state, appName: appName)

        #expect(model.workspaces.flatMap(\.windows).map(\.visibility) == [.shown, .shown, .parked])
    }

    /// A left-alone window is never parked, so it reads `shown` in a hidden
    /// workspace; a window sent into a hidden workspace is parked.
    @Test func `a left-alone window of a hidden workspace is shown, and a send into one parks the window`() {
        var leftAlone = state
        leftAlone.windows[WindowKey(rawValue: 2)]?.visibility = .shown(
            frame: Frame(x: 1552, y: 60, width: 800, height: 500))
        leftAlone.windows[WindowKey(rawValue: 2)]?.isLeftAlone = true
        var sent = state
        _ = sent.handle(.sendWindow(WindowKey(rawValue: 1), to: WorkspaceID(rawValue: 2)))
        expectInvariantsHold(sent)

        #expect(
            ReadModel(state: leftAlone, appName: appName).workspaces[2].windows.map(\.visibility) == [.shown])
        #expect(
            ReadModel(state: sent, appName: appName).workspaces[2].windows.first { $0.key == 1 }?.visibility
                == .parked)
    }

    @Test func `park frames, park points, titles and bindings stay out of the revision key`() {
        var moved = state
        moved.windows[WindowKey(rawValue: 2)]?.visibility = .parked(lastShown: Frame(x: 1, y: 2, width: 3, height: 4))
        moved.windows[WindowKey(rawValue: 2)]?.parkedTopLeft = CGPoint(x: 5, y: 6)
        moved.windows[WindowKey(rawValue: 2)]?.fingerprint.title = "Retitled"
        moved.windows[WindowKey(rawValue: 2)]?.binding = LiveBinding(pid: 9, processStart: 9, windowID: 99)

        #expect(ReadModel.revisionKey(of: moved) == ReadModel.revisionKey(of: state))
    }

    @Test func `a workspace's preferred slot is in the model, connected or not, and in the revision key`() {
        var preferring = state
        _ = preferring.handle(
            .displayProfilesChanged(
                profiles: [DisplayProfile(name: "trabalho", preferredDisplays: [2: "externo 01"])],
                active: "trabalho"))

        #expect(
            ReadModel(state: preferring, appName: appName).workspaces.map(\.preferredDisplay)
                == [nil, "externo 01", nil])
        #expect(ReadModel.revisionKey(of: preferring) != ReadModel.revisionKey(of: state))
    }

    /// The side display shows the hidden "Overflow", then "Empty" again: the
    /// desk is back as it was, so an if-revision that saw it still holds.
    @Test func `the revision key of a desk equals its key once a change is undone`() {
        let before = state
        var changed = before
        _ = changed.handle(.switchTo(WorkspaceID(rawValue: 2), display: side.id))
        expectInvariantsHold(changed)
        var undone = changed
        _ = undone.handle(.switchTo(WorkspaceID(rawValue: 3), display: side.id))
        expectInvariantsHold(undone)

        #expect(ReadModel.revisionKey(of: changed) != ReadModel.revisionKey(of: before))
        #expect(ReadModel.revisionKey(of: undone) == ReadModel.revisionKey(of: before))
    }

    @Test func `the changed parts of two keys name what differs, coarsely, and nothing for the same desk`() {
        let key = ReadModel.revisionKey(of: state)
        var switched = state
        _ = switched.handle(.switchTo(WorkspaceID(rawValue: 2), display: side.id))
        var renamed = state
        renamed.workspaces[0].name = "Work"
        var added = state
        added.workspaces.append(Workspace(id: WorkspaceID(rawValue: 9), number: nil, name: "Spare", arrangements: [:]))
        var showingAll = state
        showingAll.desk.view = .showingAll
        var retitled = state
        retitled.windows[WindowKey(rawValue: 1)]?.fingerprint.title = "Shopping"

        #expect(key.changedParts(since: key) == [])
        #expect(ReadModel.revisionKey(of: retitled).changedParts(since: key) == [])
        #expect(
            ReadModel.revisionKey(of: switched).changedParts(since: key) == [
                "displays", "workspace:id:3.zones", "workspace:id:2.windows", "workspace:id:2.zones",
            ])
        #expect(ReadModel.revisionKey(of: renamed).changedParts(since: key) == ["workspace:id:1"])
        #expect(ReadModel.revisionKey(of: added).changedParts(since: key) == ["workspaces"])
        #expect(key.changedParts(since: ReadModel.revisionKey(of: added)) == ["workspaces"])
        #expect(ReadModel.revisionKey(of: showingAll).changedParts(since: key) == ["showingAll"])
    }

    // MARK: Waiting places

    /// `state` with a fourth, untitled window of an app with no name in
    /// "Code"; then that window and Terminal's leave waiting places, in
    /// that order, and Notes's window a provisional one: "Code" has no
    /// window left.
    private func withPlaces(validUntil: Duration = .seconds(600)) -> WorkspaceState {
        var state = state
        let unnamed = tracked(
            4, app: "org.example.Unnamed", title: nil,
            visibility: .shown(frame: Frame(x: 0, y: 40, width: 600, height: 400)),
            display: main.id)
        state.windows[unnamed.key] = unnamed
        let (id, added) = member(4, app: "org.example.Unnamed", window: 4)
        state.workspaces[0].members[id] = added
        state.capturePlace(of: WindowKey(rawValue: 4), as: .waiting(validUntil: validUntil))
        state.capturePlace(of: WindowKey(rawValue: 3), as: .waiting(validUntil: validUntil))
        state.capturePlace(of: WindowKey(rawValue: 1), as: .provisional(closedAt: .seconds(0)))
        return state
    }

    @Test func `a workspace lists its waiting places in member-id order with every key, and no provisional place`()
        throws
    {
        let state = withPlaces()
        expectInvariantsHold(state)

        let model = ReadModel(state: state, appName: appName)

        #expect(model.schemaVersion == 11)
        let code = model.workspaces[0]
        #expect(code.windows == [])
        #expect(code.waiting.map(\.bundleId) == ["com.apple.Terminal", "org.example.Unnamed"])
        #expect(code.waiting.map(\.app) == ["Terminal", nil])
        #expect(code.waiting.map(\.title) == ["~ — zsh", nil])
        let json = try JSONSerialization.jsonObject(with: model.encoded()) as? [String: Any]
        let workspaces = try #require(json?["workspaces"] as? [[String: Any]])
        let waiting = try #require(workspaces[0]["waiting"] as? [[String: Any]])
        #expect(waiting.map { Set($0.keys) } == [["app", "bundleId", "title"], ["app", "bundleId", "title"]])
        #expect(waiting[1]["app"] is NSNull)
        #expect(waiting[1]["title"] is NSNull)
        #expect(workspaces.dropFirst().map { ($0["waiting"] as? [Any])?.count } == [0, 0])
    }

    @Test
    func `a place that appears or goes changes the revision and names the workspace's waiting, a retitle neither`() {
        let places = withPlaces()
        let key = ReadModel.revisionKey(of: places)
        var gone = places
        gone.waitingPlaces.removeAll { $0.member == MemberID(rawValue: 3) }
        let goneKey = ReadModel.revisionKey(of: gone)
        var retitled = places
        for index in retitled.waitingPlaces.indices { retitled.waitingPlaces[index].title = "Renamed" }

        #expect(key.workspaces[0].waiting.allSatisfy { $0.app == nil && $0.title == nil })
        #expect(goneKey != key)
        #expect(goneKey.changedParts(since: key) == ["workspace:id:1.waiting"])
        #expect(key.changedParts(since: goneKey) == ["workspace:id:1.waiting"])
        #expect(ReadModel.revisionKey(of: retitled) == key)
        #expect(ReadModel.revisionKey(of: retitled).changedParts(since: key) == [])
    }

    /// The places' validity is transient, so a state read from the file
    /// has none, and nothing filters its places.
    @Test func `from the file the places are listed as they are, one past its validity included`() throws {
        let places = withPlaces(validUntil: .zero)
        let decoded = try RuntimeStateCodec.decode(RuntimeStateCodec.encode(places))

        let model = ReadModel(state: decoded, appName: appName)

        #expect(model.source == .file)
        #expect(decoded.placeClock == PlaceClock())
        #expect(model.workspaces[0].waiting.map(\.bundleId) == ["com.apple.Terminal", "org.example.Unnamed"])
        #expect(model.workspaces[0].waiting == ReadModel(state: places, appName: appName).workspaces[0].waiting)
    }
}
