import CoreGraphics
import KokoCore
import KokoPlatform
import Testing

struct PanelPlacementTests {

    /// The screens of `displays` as AppKit reports them: bottom-left origin,
    /// y up, the main display first.
    private static func screens(_ displays: [Display]) -> [PanelPlacement.Screen] {
        let mainHeight = displays.first { $0.isMain }?.frame.height ?? 0
        let ordered = displays.filter(\.isMain) + displays.filter { !$0.isMain }
        return ordered.map { display in
            PanelPlacement.Screen(
                uuid: display.id.uuid,
                frame: CoordinateFlip.flip(display.frame.rect, mainDisplayHeight: mainHeight),
                visibleFrame: CoordinateFlip.flip(display.visibleFrame.rect, mainDisplayHeight: mainHeight))
        }
    }

    private static let arrangementA = screens(OwnerDisplays.arrangementA)
    private static let size = CGSize(width: 480, height: 300)

    @Test(arguments: [(OwnerDisplays.macBookID, 0), (OwnerDisplays.externalID, 1)])
    func `a display is matched to its screen by UUID and index`(id: DisplayID, index: Int) {
        #expect(PanelPlacement.index(of: id, in: Self.arrangementA) == index)
    }

    @Test func `an unknown display falls back to the main screen`() {
        let unknown = DisplayID(uuid: "00000000-0000-0000-0000-000000000000", index: 0)
        #expect(PanelPlacement.index(of: unknown, in: Self.arrangementA) == 0)
        #expect(
            PanelPlacement.index(of: DisplayID(uuid: OwnerDisplays.externalID.uuid, index: 1), in: Self.arrangementA)
                == 0)
    }

    @Test func `no screen gives no index`() {
        #expect(PanelPlacement.index(of: OwnerDisplays.macBookID, in: []) == nil)
    }

    /// Two identical monitors share a UUID; the one further left is index 0,
    /// whatever order AppKit lists them in.
    @Test(arguments: [(0, 2), (1, 1)])
    func `twin monitors are told apart by position`(index: Int, screen: Int) {
        let twin = "D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21"
        let screens = [
            PanelPlacement.Screen(
                uuid: "MAIN", frame: CGRect(x: 0, y: 0, width: 1470, height: 956),
                visibleFrame: CGRect(x: 0, y: 0, width: 1470, height: 923)),
            PanelPlacement.Screen(
                uuid: twin, frame: CGRect(x: 1470, y: 0, width: 1920, height: 1080),
                visibleFrame: CGRect(x: 1470, y: 0, width: 1920, height: 1050)),
            PanelPlacement.Screen(
                uuid: twin, frame: CGRect(x: -1920, y: 0, width: 1920, height: 1080),
                visibleFrame: CGRect(x: -1920, y: 0, width: 1920, height: 1050)),
        ]
        #expect(PanelPlacement.index(of: DisplayID(uuid: twin, index: index), in: screens) == screen)
    }

    /// `LiveDisplayProvider` leaves out a screen with no UUID, so it never
    /// counts toward another screen's index.
    @Test func `a screen without a UUID is never matched`() {
        let screens = [
            PanelPlacement.Screen(
                uuid: nil, frame: CGRect(x: 0, y: 0, width: 1470, height: 956),
                visibleFrame: CGRect(x: 0, y: 0, width: 1470, height: 923)),
            PanelPlacement.Screen(
                uuid: "AW", frame: CGRect(x: 1470, y: 0, width: 1920, height: 1080),
                visibleFrame: CGRect(x: 1470, y: 0, width: 1920, height: 1050)),
        ]
        #expect(PanelPlacement.index(of: DisplayID(uuid: "AW", index: 0), in: screens) == 1)
    }

    /// MVP 02 placed both panels on the first screen: the build panel's top
    /// 12 pt below its visible frame's top, the name prompt's a quarter of
    /// the visible height down, both centred. On the MacBook (visible frame
    /// 0, 66, 1470 × 857 in AppKit space) these are those frames; on the
    /// AW2724HF above it (-242, 956, 1920 × 1050) the same rule.
    @Test(arguments: [
        (PanelPlacement.Panel.buildPanel, OwnerDisplays.macBookID, CGPoint(x: 495, y: 911)),
        (PanelPlacement.Panel.namePrompt, OwnerDisplays.macBookID, CGPoint(x: 495, y: 708.75)),
        (PanelPlacement.Panel.buildPanel, OwnerDisplays.externalID, CGPoint(x: 478, y: 1994)),
        (PanelPlacement.Panel.namePrompt, OwnerDisplays.externalID, CGPoint(x: 478, y: 1743.5)),
    ])
    func `a panel sits on its display at MVP 02's placement`(
        panel: PanelPlacement.Panel, display: DisplayID, topLeft: CGPoint
    ) {
        #expect(PanelPlacement.topLeft(of: panel, size: Self.size, on: display, among: Self.arrangementA) == topLeft)
    }

    @Test(arguments: [PanelPlacement.Panel.buildPanel, .namePrompt])
    func `on the MacBook a panel sits where MVP 02 put it`(panel: PanelPlacement.Panel) {
        let visible = Self.arrangementA[0].visibleFrame
        let mvp02 =
            switch panel {
            case .buildPanel: CGPoint(x: visible.midX - Self.size.width / 2, y: visible.maxY - 12)
            case .namePrompt: CGPoint(x: visible.midX - Self.size.width / 2, y: visible.maxY - visible.height / 4)
            }
        #expect(
            PanelPlacement.topLeft(of: panel, size: Self.size, on: OwnerDisplays.macBookID, among: Self.arrangementA)
                == mvp02)
    }

    @Test func `an unknown display places the panel on the main screen`() {
        let unknown = DisplayID(uuid: "00000000-0000-0000-0000-000000000000", index: 0)
        #expect(
            PanelPlacement.topLeft(of: .buildPanel, size: Self.size, on: unknown, among: Self.arrangementA)
                == CGPoint(x: 495, y: 911))
    }

    @Test func `no screen gives no placement`() {
        #expect(PanelPlacement.topLeft(of: .namePrompt, size: Self.size, on: OwnerDisplays.macBookID, among: []) == nil)
    }
}
