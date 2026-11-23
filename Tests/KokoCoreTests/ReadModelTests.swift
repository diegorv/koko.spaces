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
                  "displays" : [
                    {
                      "activeWorkspace" : 1,
                      "frame" : {
                        "height" : 982,
                        "width" : 1512,
                        "x" : 0,
                        "y" : 0
                      },
                      "id" : "37D8832A-2D66-02CA-B9F7-8F30A301B230#0",
                      "isMain" : true,
                      "visibleFrame" : {
                        "height" : 949,
                        "width" : 1512,
                        "x" : 0,
                        "y" : 33
                      }
                    },
                    {
                      "activeWorkspace" : 3,
                      "frame" : {
                        "height" : 1440,
                        "width" : 2560,
                        "x" : 1512,
                        "y" : 0
                      },
                      "id" : "9A1C55E0-4B1F-4C3D-8E2A-7D6B5C4A3B21#0",
                      "isMain" : false,
                      "visibleFrame" : {
                        "height" : 1415,
                        "width" : 2560,
                        "x" : 1512,
                        "y" : 0
                      }
                    }
                  ],
                  "schemaVersion" : 5,
                  "workspaces" : [
                    {
                      "id" : 1,
                      "name" : "Code",
                      "number" : 1,
                      "windows" : [
                        {
                          "app" : "Notes",
                          "bundleId" : "com.apple.Notes",
                          "display" : "37D8832A-2D66-02CA-B9F7-8F30A301B230#0",
                          "placement" : "free",
                          "title" : "Groceries",
                          "zone" : null
                        },
                        {
                          "app" : "Terminal",
                          "bundleId" : "com.apple.Terminal",
                          "display" : "37D8832A-2D66-02CA-B9F7-8F30A301B230#0",
                          "placement" : "zone",
                          "title" : "~ — zsh",
                          "zone" : 2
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
                      "windows" : [
                        {
                          "app" : null,
                          "bundleId" : "org.example.Unnamed",
                          "display" : "9A1C55E0-4B1F-4C3D-8E2A-7D6B5C4A3B21#0",
                          "placement" : "free",
                          "title" : null,
                          "zone" : null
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
                  "displays" : [

                  ],
                  "schemaVersion" : 5,
                  "workspaces" : [

                  ]
                }
                """)
    }
}
