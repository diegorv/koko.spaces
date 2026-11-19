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
            arrangements: [state.currentConfiguration: Arrangement(zoneLayouts: [:], placements: [:])])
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
        // The key set never varies: a not-ready snapshot still carries `active`, as null.
        let json = try #require(JSONSerialization.jsonObject(with: snapshot.encoded()) as? [String: Any])
        #expect(json["active"] is NSNull)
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
}
