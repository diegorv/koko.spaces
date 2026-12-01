import Foundation
import KokoCore
import Testing

struct AuditDisplayLateNameTests {
    @Test func lateNameRecallsTheSavedDeskBeforeQuit() throws {
        var panel = Fixtures.mainDisplay
        panel.isBuiltIn = true
        var named = Fixtures.sideDisplay
        named.name = "DELL"
        var unknown = named
        unknown.name = nil
        let profile = DisplayProfile(name: "Work", rules: [SlotRule(slot: "desk", nameContains: "DELL")])
        let apps = [Fixtures.app(pid: 715, windows: [Fixtures.window(42, Frame(x: 100, y: 100, width: 440, height: 320))])]
        var state = Fixtures.launchedState(displays: [panel, named], apps: apps)
        _ = state.handle(.displayProfilesChanged(profiles: [profile], active: "Work"))
        let original = try #require(state.desk.shown[named.id])
        _ = state.handle(.createWorkspace(name: "Review", display: named.id))
        let saved = try #require(state.desk.shown[named.id])
        #expect(original != saved)
        _ = state.handle(.saveArrangement(at: Fixtures.savedAt))
        _ = state.handle(.switchTo(original, display: named.id))
        for screens in [[panel], [panel, unknown], [panel, named]] {
            _ = state.handle(.observed(Fixtures.observation(displays: screens, apps: apps)))
        }
        #expect(state.combination == "built-in,desk")
        #expect(state.savedArrangement?.shown["desk"] == saved)
        #expect(state.desk.shown[named.id] == saved)
        _ = state.handle(.quit(at: Fixtures.savedAt + 60))
        #expect(state.savedArrangement?.shown["desk"] == saved)
    }
}
