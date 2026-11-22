import CoreGraphics
import KokoCore
import KokoPlatform
import Testing

/// The zone overlay's panel frame: one display's zones, never a rect across two displays.
struct ZoneOverlayTests {
    private let macBook = OwnerDisplays.arrangementA[0]
    private let external = OwnerDisplays.arrangementA[1]

    @Test func `the panel covers one display's zones and stays inside that display's frame`() throws {
        let halves = [
            Frame(x: -242, y: -1_050, width: 960, height: 1_050), Frame(x: 718, y: -1_050, width: 960, height: 1_050),
        ]
        let model = ZoneOverlayModel(display: external.id, zones: halves, highlighted: nil)

        let frame = try #require(ZoneOverlay.panelFrame(for: model, displays: OwnerDisplays.arrangementA))

        #expect(frame == CGRect(x: -242, y: -1_050, width: 1_920, height: 1_050))
        #expect(external.frame.rect.contains(frame))
    }

    @Test func `zones reaching past the named display are clipped to its frame`() throws {
        let model = ZoneOverlayModel(
            display: external.id,
            zones: [Frame(x: -242, y: -1_050, width: 960, height: 1_050), Frame(x: 0, y: 33, width: 735, height: 857)],
            highlighted: nil)

        let frame = try #require(ZoneOverlay.panelFrame(for: model, displays: OwnerDisplays.arrangementA))

        #expect(external.frame.rect.contains(frame))
        #expect(macBook.frame.rect.intersection(frame).isEmpty)
    }

    @Test func `no zones or a display that is not connected give no panel`() {
        let hidden = ZoneOverlayModel(display: nil, zones: [], highlighted: nil)
        let gone = ZoneOverlayModel(
            display: DisplayID(uuid: "00000000-0000-0000-0000-000000000000", index: 0),
            zones: [Frame(x: 0, y: 33, width: 735, height: 857)], highlighted: nil)

        #expect(ZoneOverlay.panelFrame(for: hidden, displays: OwnerDisplays.arrangementA) == nil)
        #expect(ZoneOverlay.panelFrame(for: gone, displays: OwnerDisplays.arrangementA) == nil)
    }

    @Test func `on arrangement A a drag from the MacBook onto the AW2724HF never gives a panel across both displays`()
        throws
    {
        let terminalFrame = Frame(x: 40, y: 60, width: 800, height: 500)
        let titleBar = CGPoint(x: 400, y: 70)
        var state = WorkspaceState()
        _ = state.handle(
            .launched(
                persisted: nil,
                observation: Observation(
                    displays: OwnerDisplays.arrangementA,
                    apps: [
                        ObservedApp(
                            bundleID: BundleID(rawValue: "com.apple.Terminal"), pid: 501, processStart: 5_010,
                            activationPolicy: .regular, isKoko: false,
                            answer: .answered([
                                WindowCandidate(
                                    role: "AXWindow", subrole: "AXStandardWindow", windowID: 11, frame: terminalFrame)
                            ]))
                    ]),
                bootSession: BootSessionID(rawValue: 1)))
        _ = state.handle(.setBuildMode(true))
        _ = state.handle(
            .pointer(
                .down(
                    location: titleBar, window: WindowListEntry(windowID: 11, pid: 501, layer: 0, bounds: terminalFrame)
                )))
        var named: Set<DisplayID> = []

        for cursor in stride(from: 600.0, through: -900, by: -50).map({ CGPoint(x: 400, y: $0) }) {
            _ = state.handle(
                .pointer(
                    .dragged(
                        location: cursor,
                        frame: Frame(
                            x: terminalFrame.x + cursor.x - titleBar.x, y: terminalFrame.y + cursor.y - titleBar.y,
                            width: terminalFrame.width, height: terminalFrame.height))))
            let model = ZoneOverlayModel(state)
            let frame = try #require(
                ZoneOverlay.panelFrame(for: model, displays: state.displays), "cursor at \(cursor)")
            let holding = state.displays.filter { $0.frame.rect.contains(frame) }.map(\.id)
            #expect(holding == [model.display].compactMap { $0 }, "cursor at \(cursor): \(frame)")
            if let display = model.display { named.insert(display) }
        }
        #expect(named == [macBook.id, external.id])
    }
}
