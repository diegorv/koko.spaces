import Foundation
import KokoCore
import Testing

struct AuditLateDisplayNameTests {
    @Test func lateNameRestoresSavedDeskBeforeQuitOverwritesIt() throws {
        var panel = Fixtures.mainDisplay
        panel.isBuiltIn = true
        var external = Fixtures.sideDisplay
        external.name = "DELL Monitor"
        let profile = DisplayProfile(name: "Work", rules: [SlotRule(slot: "Office", nameContains: "DELL")])
        let apps = [Fixtures.app(pid: 410, bundleID: "com.apple.Terminal", windows: [Fixtures.window(11, Frame(x: 40, y: 60, width: 800, height: 500))])]
        var state = Fixtures.launchedState(displays: [panel, external], apps: apps)
        _ = state.handle(.displayProfilesChanged(profiles: [profile], active: "Work"))
        _ = state.handle(.saveArrangement(at: Fixtures.savedAt))
        let saved = try #require(state.savedArrangement)
        let savedWorkspace = try #require(saved.shown["Office"])
        _ = state.handle(.createWorkspace(name: "Later", display: external.id))
        let later = try #require(state.desk.shown[external.id])
        try #require(savedWorkspace != later)
        _ = state.handle(.observed(Fixtures.observation(displays: [panel], apps: apps)))
        var unnamed = external
        unnamed.name = ""
        _ = state.handle(.observed(Fixtures.observation(displays: [panel, unnamed], apps: apps)))
        try #require(state.desk.shown[external.id] == later)
        _ = state.handle(.observed(Fixtures.observation(displays: [panel, external], apps: apps)))
        try #require(state.savedArrangement == saved)
        #expect(state.desk.shown[external.id] == savedWorkspace)
        _ = state.handle(.quit(at: Fixtures.savedAt.addingTimeInterval(60)))
        #expect(state.savedArrangement?.shown["Office"] == savedWorkspace)
    }
}
