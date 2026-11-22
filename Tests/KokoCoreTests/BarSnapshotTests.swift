import Foundation
import KokoCore
import Testing

struct BarSnapshotTests {

    private let names: [String: String] = [
        "com.google.Chrome": "Google Chrome", "com.apple.Terminal": "Terminal", "com.apple.Notes": "Notes",
    ]

    private func appName(_ bundleID: BundleID) -> String? { names[bundleID.rawValue] }

    private func workspace(_ id: Int, number: Int?, name: String, in state: WorkspaceState) -> Workspace {
        Workspace(
            id: WorkspaceID(rawValue: id), number: number, name: name,
            arrangements: [state.currentConfiguration: Arrangement(zoneLayout: nil, placements: [:])])
    }

    @Test func `the Contract's example keeps id, number and name apart and gives the active workspace's id`() {
        var state = Fixtures.launchedState(apps: [
            Fixtures.app(
                pid: 501, bundleID: "com.google.Chrome",
                windows: [Fixtures.window(11, Frame(x: 40, y: 60, width: 800, height: 500))])
        ])
        state.workspaces += [
            workspace(4, number: 2, name: "Workspace 3", in: state),
            workspace(7, number: nil, name: "Overflow", in: state),
        ]
        _ = state.handle(.switchTo(WorkspaceID(rawValue: 4)))
        expectInvariantsHold(state)

        let snapshot = BarSnapshot(state: state, pid: 68444, appName: appName)

        #expect(snapshot.protocolVersion == 1)
        #expect(snapshot.pid == 68444)
        #expect(snapshot.ready)
        #expect(snapshot.active == 4)
        #expect(
            snapshot.workspaces == [
                BarSnapshot.Workspace(
                    id: 1, number: 1, name: "Workspace 1",
                    apps: [BarSnapshot.App(bundleId: "com.google.Chrome", appName: "Google Chrome")]),
                BarSnapshot.Workspace(id: 4, number: 2, name: "Workspace 3", apps: []),
                BarSnapshot.Workspace(id: 7, number: nil, name: "Overflow", apps: []),
            ])
    }

    @Test func `the state before the first launched event is not ready and has no workspaces`() throws {
        // The invariants hold from the first `launched` event on; this state comes before it.
        let state = WorkspaceState()

        let snapshot = BarSnapshot(state: state, pid: 68444, appName: appName)

        #expect(!snapshot.ready)
        #expect(snapshot.active == nil)
        #expect(snapshot.workspaces == [])
        #expect(snapshot.displays == [])
        // The key set never varies: a not-ready snapshot still carries `active`, as null.
        let json = try #require(JSONSerialization.jsonObject(with: snapshot.encoded()) as? [String: Any])
        #expect(json["active"] is NSNull)
        #expect((json["displays"] as? [Any])?.isEmpty == true)
    }

    @Test func `two windows of one app give one app entry, and apps are ordered by bundle id`() {
        let frame = Frame(x: 40, y: 60, width: 800, height: 500)
        let state = Fixtures.launchedState(apps: [
            Fixtures.app(
                pid: 501, bundleID: "com.apple.Terminal",
                windows: [Fixtures.window(11, frame), Fixtures.window(12, frame)]),
            Fixtures.app(pid: 502, bundleID: "com.apple.Notes", windows: [Fixtures.window(21, frame)]),
        ])
        expectInvariantsHold(state)
        #expect(state.workspaces.first?.members.count == 3)

        let snapshot = BarSnapshot(state: state, pid: 68444, appName: appName)

        #expect(
            snapshot.workspaces.first?.apps == [
                BarSnapshot.App(bundleId: "com.apple.Notes", appName: "Notes"),
                BarSnapshot.App(bundleId: "com.apple.Terminal", appName: "Terminal"),
            ])
    }

    @Test func `an app whose name the lookup cannot give uses its bundle id as its name`() {
        let state = Fixtures.launchedState(apps: [
            Fixtures.app(
                pid: 501, bundleID: "org.example.Unnamed",
                windows: [Fixtures.window(11, Frame(x: 40, y: 60, width: 800, height: 500))])
        ])
        expectInvariantsHold(state)

        let snapshot = BarSnapshot(state: state, pid: 68444, appName: appName)

        #expect(
            snapshot.workspaces.first?.apps == [
                BarSnapshot.App(bundleId: "org.example.Unnamed", appName: "org.example.Unnamed")
            ])
    }

    /// Pins the Contract's keys: a renamed field, or an unnumbered workspace
    /// dropping its `number` key, fails here.
    @Test func `a small state encodes to the Contract's JSON with null for an unnumbered workspace`() throws {
        var state = Fixtures.launchedState(apps: [
            Fixtures.app(
                pid: 501, bundleID: "com.apple.Terminal",
                windows: [Fixtures.window(11, Frame(x: 40, y: 60, width: 800, height: 500))])
        ])
        state.workspaces.append(workspace(2, number: nil, name: "Overflow", in: state))
        expectInvariantsHold(state)
        let snapshot = BarSnapshot(state: state, pid: 68444, appName: appName)

        let data = try snapshot.encoded()

        #expect(
            String(decoding: data, as: UTF8.self) == """
                {
                  "active" : 1,
                  "displays" : [
                    {
                      "active" : 1,
                      "frame" : {
                        "height" : 982,
                        "width" : 1512,
                        "x" : 0,
                        "y" : 0
                      },
                      "id" : "37D8832A-2D66-02CA-B9F7-8F30A301B230#0",
                      "isMain" : true
                    }
                  ],
                  "focused" : 1,
                  "pid" : 68444,
                  "protocolVersion" : 1,
                  "ready" : true,
                  "workspaces" : [
                    {
                      "apps" : [
                        {
                          "appName" : "Terminal",
                          "bundleId" : "com.apple.Terminal"
                        }
                      ],
                      "id" : 1,
                      "name" : "Workspace 1",
                      "number" : 1
                    },
                    {
                      "apps" : [

                      ],
                      "id" : 2,
                      "name" : "Overflow",
                      "number" : null
                    }
                  ]
                }
                """)
        #expect(try JSONDecoder().decode(BarSnapshot.self, from: data) == snapshot)
    }

    /// Arrangement A with Terminal's window on the MacBook: workspace 1 on
    /// the MacBook, the main display, and workspace 2 on the AW2724HF.
    private var twoDisplays: WorkspaceState {
        Fixtures.launchedState(
            displays: Fixtures.arrangementA,
            apps: [
                Fixtures.app(
                    pid: 501, bundleID: "com.apple.Terminal",
                    windows: [Fixtures.window(11, Frame(x: 40, y: 60, width: 800, height: 500))])
            ])
    }

    /// Pins `displays`: a renamed field, a display out of order or `active`
    /// following another display fails here.
    @Test func `with two displays the snapshot lists both, main first, and active stays the main display's`() throws {
        let state = twoDisplays
        expectInvariantsHold(state)
        #expect(
            state.desk.shown == [
                Fixtures.macBookID: WorkspaceID(rawValue: 1), Fixtures.externalID: WorkspaceID(rawValue: 2),
            ])

        let data = try BarSnapshot(state: state, pid: 68444, appName: appName).encoded()

        #expect(
            String(decoding: data, as: UTF8.self) == """
                {
                  "active" : 1,
                  "displays" : [
                    {
                      "active" : 1,
                      "frame" : {
                        "height" : 956,
                        "width" : 1470,
                        "x" : 0,
                        "y" : 0
                      },
                      "id" : "6B1F0C2E-8A3D-4E5F-9B7A-2C4D6E8F0A13#0",
                      "isMain" : true
                    },
                    {
                      "active" : 2,
                      "frame" : {
                        "height" : 1080,
                        "width" : 1920,
                        "x" : -242,
                        "y" : -1080
                      },
                      "id" : "D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21#0",
                      "isMain" : false
                    }
                  ],
                  "focused" : 1,
                  "pid" : 68444,
                  "protocolVersion" : 1,
                  "ready" : true,
                  "workspaces" : [
                    {
                      "apps" : [
                        {
                          "appName" : "Terminal",
                          "bundleId" : "com.apple.Terminal"
                        }
                      ],
                      "id" : 1,
                      "name" : "Workspace 1",
                      "number" : 1
                    },
                    {
                      "apps" : [

                      ],
                      "id" : 2,
                      "name" : "Workspace 2",
                      "number" : 2
                    }
                  ]
                }
                """)
        #expect(
            try JSONDecoder().decode(BarSnapshot.self, from: data)
                == BarSnapshot(state: state, pid: 68444, appName: appName))
    }

    /// The bar lights one workspace on every display, as AeroSpace's does:
    /// the one the focused display shows.
    @Test func `focused names the workspace the focused display shows, the main display's when none is focused`() {
        var state = twoDisplays
        #expect(state.focusedDisplay == nil)
        #expect(BarSnapshot(state: state, pid: 68444, appName: appName).focused == 1)

        state.focusedDisplay = Fixtures.externalID
        let snapshot = BarSnapshot(state: state, pid: 68444, appName: appName)

        #expect(snapshot.focused == 2)
        #expect(snapshot.active == 1)
    }

    @Test func `in arrangement B the AW2724HF is main, so it comes first and gives active`() {
        let state = Fixtures.launchedState(displays: Fixtures.arrangementB)
        expectInvariantsHold(state)
        let shownOnAW = state.desk.shown[Fixtures.externalID]?.rawValue

        let snapshot = BarSnapshot(state: state, pid: 68444, appName: appName)

        #expect(snapshot.displays.map(\.id) == [Fixtures.externalID.key, Fixtures.macBookID.key])
        #expect(snapshot.displays.map(\.isMain) == [true, false])
        #expect(snapshot.displays.first?.frame == BarSnapshot.Frame(x: 0, y: 0, width: 1920, height: 1080))
        #expect(snapshot.active == shownOnAW)
        #expect(snapshot.displays.first?.active == shownOnAW)
    }

    @Test func `the same desk encodes to the same bytes, whatever order the displays were observed in`() throws {
        let state = twoDisplays
        var reordered = state
        reordered.displays.reverse()

        let bytes = try BarSnapshot(state: state, pid: 68444, appName: appName).encoded()

        #expect(try BarSnapshot(state: state, pid: 68444, appName: appName).encoded() == bytes)
        #expect(try BarSnapshot(state: reordered, pid: 68444, appName: appName).encoded() == bytes)
    }

    @Test func `past the main display the others go left to right, and at the same x top to bottom`() {
        func display(_ uuid: String, x: Double, y: Double, isMain: Bool = false) -> Display {
            let frame = Frame(x: x, y: y, width: 1920, height: 1080)
            return Display(id: DisplayID(uuid: uuid, index: 0), frame: frame, visibleFrame: frame, isMain: isMain)
        }
        let main = display("00000000-0000-0000-0000-00000000000A", x: 0, y: 0, isMain: true)
        let left = display("00000000-0000-0000-0000-00000000000B", x: -1920, y: 0)
        let rightAbove = display("00000000-0000-0000-0000-00000000000C", x: 1920, y: -1080)
        let rightBelow = display("00000000-0000-0000-0000-00000000000D", x: 1920, y: 0)
        var state = WorkspaceState()
        state.displays = [rightBelow, main, rightAbove, left]

        #expect(state.displaysInReadingOrder == [main, left, rightAbove, rightBelow])
    }
}
