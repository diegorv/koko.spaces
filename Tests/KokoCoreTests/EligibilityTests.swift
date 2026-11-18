import KokoCore
import Testing

struct EligibilityTests {

    /// One table row: a window candidate, its app, and whether koko manages it at first sight.
    struct Row: Sendable, CustomTestStringConvertible {
        let name: String
        let candidate: WindowCandidate
        var app = Fixtures.app(pid: 501)
        let isManaged: Bool

        var testDescription: String { name }
    }

    private static func standard(
        windowID: UInt32 = 101, layer: Int = 0, width: Double = 900, height: Double = 600,
        isPositionSettable: Bool = true, isMinimized: Bool = false
    ) -> WindowCandidate {
        WindowCandidate(
            role: "AXWindow", subrole: "AXStandardWindow", windowID: windowID, layer: layer,
            frame: Frame(x: 40, y: 60, width: width, height: height), isPositionSettable: isPositionSettable,
            isMinimized: isMinimized)
    }

    private static func window(role: String = "AXWindow", subrole: String?) -> WindowCandidate {
        WindowCandidate(
            role: role, subrole: subrole, windowID: 101, frame: Frame(x: 40, y: 60, width: 900, height: 600))
    }

    static let rules: [Row] = [
        Row(name: "a standard window of a regular app", candidate: standard(), isManaged: true),
        Row(name: "a standard window exactly 100×50", candidate: standard(width: 100, height: 50), isManaged: true),
        Row(name: "a dialog", candidate: window(subrole: "AXDialog"), isManaged: false),
        Row(name: "a system dialog", candidate: window(subrole: "AXSystemDialog"), isManaged: false),
        Row(name: "a floating panel", candidate: window(subrole: "AXFloatingWindow"), isManaged: false),
        Row(name: "a window with no subrole", candidate: window(subrole: nil), isManaged: false),
        Row(name: "a sheet", candidate: window(role: "AXSheet", subrole: nil), isManaged: false),
        Row(name: "a window at layer 3", candidate: standard(layer: 3), isManaged: false),
        Row(name: "a window at layer -1", candidate: standard(layer: -1), isManaged: false),
        Row(name: "a 99×49 window", candidate: standard(width: 99, height: 49), isManaged: false),
        Row(name: "a 99×600 window", candidate: standard(width: 99, height: 600), isManaged: false),
        Row(name: "a 900×49 window", candidate: standard(width: 900, height: 49), isManaged: false),
        Row(name: "a zero window id", candidate: standard(windowID: 0), isManaged: false),
        Row(
            name: "a window whose position cannot be set", candidate: standard(isPositionSettable: false),
            isManaged: false),
        Row(name: "a window minimized at first sight", candidate: standard(isMinimized: true), isManaged: false),
        Row(
            name: "koko's own window", candidate: standard(), app: Fixtures.app(pid: 501, isKoko: true),
            isManaged: false),
        Row(
            name: "a window of an accessory-policy app", candidate: standard(),
            app: Fixtures.app(pid: 501, activationPolicy: .accessory), isManaged: false),
        Row(
            name: "a window of a prohibited-policy app", candidate: standard(),
            app: Fixtures.app(pid: 501, activationPolicy: .prohibited), isManaged: false),
    ]

    /// Transcribed from AeroSpace's AX dumps (axDumps/<file>.json5, MIT, Copyright (c) 2023 Nikita Bobko):
    /// role, subrole, size, activation policy and window level. Position settability comes from
    /// the window's `Aero.AxWritable` where the dump has it (every such row lists `AXPosition`),
    /// and is assumed for finder, terminal_app, chrome_pip and chrome_extensions_popup, whose
    /// dumps lack the field. Levels follow AeroSpace's mapping: normalWindow is
    /// layer 0, alwaysOnTopWindow is layer 3, numbers are kept as given.
    static let axDumps: [Row] = [
        dump("finder", subrole: "AXStandardWindow", 1800, 1124, layer: 0, isManaged: true),
        dump("terminal_app", subrole: "AXStandardWindow", 1767, 1113, layer: 0, isManaged: true),
        dump("apple_calendar_settings", subrole: "AXStandardWindow", 629, 646, layer: 0, isManaged: true),
        dump("chrome_pip", subrole: "AXStandardWindow", 400, 225, layer: 3, isManaged: false),
        dump("spotify_miniplayer", subrole: "AXStandardWindow", 300, 300, layer: 3, isManaged: false),
        dump("chrome_extensions_popup", subrole: "AXUnknown", 320, 537, layer: 0, isManaged: false),
        dump("ghostty_check_for_updates_2_alert", subrole: "AXDialog", 260, 252, layer: 8, isManaged: false),
        dump("transmission_torrent_inspector", subrole: "AXFloatingWindow", 921, 659, layer: 0, isManaged: false),
        dump("macos_share_window_purple_pill_sublime", subrole: "AXDialog", 66, 20, layer: 0, isManaged: false),
        dump("steam_2", subrole: "AXUnknown", 1, 1, layer: 1, isManaged: false),
        dump("about_this_mac", subrole: "AXStandardWindow", 280, 487, layer: 0, policy: .accessory, isManaged: false),
        dump("raycast", subrole: "AXSystemDialog", 750, 474, layer: 8, policy: .accessory, isManaged: false),
    ]

    private static func dump(
        _ file: String, subrole: String, _ width: Double, _ height: Double, layer: Int,
        policy: ActivationPolicy = .regular, isManaged: Bool
    ) -> Row {
        Row(
            name: "AeroSpace dump \(file)",
            candidate: WindowCandidate(
                role: "AXWindow", subrole: subrole, windowID: 14_283, layer: layer,
                frame: Frame(x: 0, y: 44, width: width, height: height)),
            app: Fixtures.app(pid: 501, activationPolicy: policy), isManaged: isManaged)
    }

    /// Feeds each sighting to one record of decisions, in order, and returns each decision.
    private func decisions(_ sightings: [(WindowCandidate, ObservedApp, seconds: Int)]) -> [Bool] {
        var eligibility = Eligibility()
        return sightings.map { candidate, app, seconds in
            eligibility.isManaged(candidate, of: app, at: .seconds(seconds))
        }
    }

    @Test(arguments: rules + axDumps)
    func `the eligibility rule decides at first sight`(row: Row) {
        #expect(decisions([(row.candidate, row.app, seconds: 10)]) == [row.isManaged])
    }

    @Test func `a window first seen non-standard and standard 2 s later becomes managed`() {
        let app = Fixtures.app(pid: 501)

        #expect(
            decisions([(Self.window(subrole: "AXUnknown"), app, seconds: 10), (Self.standard(), app, seconds: 12)])
                == [false, true])
    }

    @Test(arguments: [5, 9, 600])
    func `a window still non-standard 5 s after it was first seen stays unmanaged for good`(later: Int) {
        let app = Fixtures.app(pid: 501)
        let opening = Self.window(subrole: "AXUnknown")

        #expect(
            decisions([
                (opening, app, seconds: 10), (opening, app, seconds: 14), (Self.standard(), app, seconds: 10 + later),
            ]) == [false, false, false])
    }

    @Test func `a managed window stays managed when a later observation reports a non-standard subrole`() {
        let app = Fixtures.app(pid: 501)

        #expect(
            decisions([
                (Self.standard(), app, seconds: 10), (Self.window(subrole: "AXUnknown"), app, seconds: 11),
                (Self.window(subrole: "AXDialog"), app, seconds: 60),
            ]) == [true, true, true])
    }

    @Test func `a window first seen minimized registers once it is restored, however long that takes`() {
        let app = Fixtures.app(pid: 501)
        let minimized = Self.standard(isMinimized: true)

        #expect(
            decisions([
                (minimized, app, seconds: 10), (minimized, app, seconds: 70), (Self.standard(), app, seconds: 71),
            ])
                == [false, false, true])
    }

    @Test func `the same window id in another app is decided on its own`() {
        #expect(
            decisions([
                (Self.standard(), Fixtures.app(pid: 501), seconds: 10),
                (Self.window(subrole: "AXDialog"), Fixtures.app(pid: 502), seconds: 10),
            ]) == [true, false])
    }
}
