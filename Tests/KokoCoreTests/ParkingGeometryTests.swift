import CoreGraphics
import KokoCore
import Testing

struct ParkingGeometryTests {
    private static let terminal = BundleID(rawValue: "com.apple.Terminal")
    private static let zoom = BundleID(rawValue: "us.zoom.xos")
    private static let laptopVisible = Frame(x: 0, y: 33, width: 1512, height: 949)
    private static let monitorVisible = Frame(x: -2560, y: 25, width: 2560, height: 1415)

    @Test(arguments: [
        (laptopVisible, terminal, CGPoint(x: 1511, y: 981)),
        (laptopVisible, zoom, CGPoint(x: 1512, y: 982)),
        (monitorVisible, terminal, CGPoint(x: -1, y: 1439)),
        (monitorVisible, zoom, CGPoint(x: 0, y: 1440)),
    ])
    func `the park point is one point inside the bottom-right corner of the visible frame, and Zoom gets no offset`(
        visible: Frame, app: BundleID, expected: CGPoint
    ) {
        #expect(ParkingGeometry.parkPoint(in: visible, corner: .bottomRight, app: app) == expected)
    }

    private static let laptop = Frame(x: 0, y: 0, width: 1512, height: 982)

    @Test(arguments: [
        [laptop],
        [laptop, Frame(x: 1512, y: 0, width: 2560, height: 1440)],
        [laptop, Frame(x: 0, y: 982, width: 2560, height: 1440)],
        [laptop, Frame(x: 1512, y: 982, width: 2560, height: 1440)],
    ])
    func
        `MVP 01 limitation: the corner is bottom-right for a single display and with a display to the right of or below`(
            displays: [Frame]
        )
    {
        #expect(ParkingGeometry.corner(for: Self.laptop, among: displays) == .bottomRight)
    }
}
