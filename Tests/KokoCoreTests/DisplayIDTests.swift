import KokoCore
import Testing

struct DisplayIDTests {
    private let monitor = "5E3B2C1A-0F9D-4E8B-A7C6-1D2E3F4A5B6C"
    private let laptop = "37D8832A-2D66-02CA-B9F7-8F30A301B230"
    private let left = Frame(x: -2560, y: 0, width: 2560, height: 1440)
    private let right = Frame(x: 1512, y: 0, width: 2560, height: 1440)
    private let builtIn = Frame(x: 0, y: 0, width: 1512, height: 982)

    @Test func `two displays that report the same UUID get different ids ordered by position`() {
        let ids = DisplayID.identify([(uuid: monitor, frame: right), (uuid: monitor, frame: left)])

        #expect(ids == [DisplayID(uuid: monitor, index: 1), DisplayID(uuid: monitor, index: 0)])
    }

    @Test func `displays with their own UUIDs all get index 0`() {
        let ids = DisplayID.identify([
            (uuid: monitor, frame: right), (uuid: laptop, frame: builtIn), (uuid: monitor, frame: left),
        ])

        #expect(
            ids == [
                DisplayID(uuid: monitor, index: 1), DisplayID(uuid: laptop, index: 0),
                DisplayID(uuid: monitor, index: 0),
            ])
    }

    @Test func `displays at the same x are ordered top to bottom`() {
        let above = Frame(x: 0, y: -1440, width: 2560, height: 1440)
        let below = Frame(x: 0, y: 982, width: 2560, height: 1440)
        let ids = DisplayID.identify([(uuid: monitor, frame: below), (uuid: monitor, frame: above)])

        #expect(ids.map(\.index) == [1, 0])
    }

    @Test func `the display configuration id is the same whatever order the displays are listed in`() {
        let a = DisplayID(uuid: laptop, index: 0)
        let b = DisplayID(uuid: monitor, index: 0)
        let c = DisplayID(uuid: monitor, index: 1)

        let ids = [[a, b, c], [c, b, a], [b, a, c], [c, a, b]].map(DisplayConfigurationID.init(displays:))

        #expect(Set(ids).count == 1)
    }

    @Test func `different sets of displays have different display configuration ids`() {
        let a = DisplayID(uuid: laptop, index: 0)
        let b = DisplayID(uuid: monitor, index: 0)
        let c = DisplayID(uuid: monitor, index: 1)

        let ids = [[a], [a, b], [a, c], [a, b, c]].map(DisplayConfigurationID.init(displays:))

        #expect(Set(ids).count == 4)
    }
}
