import KokoCore
import Testing

struct IdentifierCodingKeyTests {

    @Test func `a display id survives being a dictionary key`() {
        let id = DisplayID(uuid: "37D8832A-2D66-02CA-B9F7-8F30A301B230", index: 1)

        #expect(id.codingKey.stringValue == "37D8832A-2D66-02CA-B9F7-8F30A301B230#1")
        #expect(DisplayID(codingKey: id.codingKey) == id)
    }

    @Test func `a display configuration id survives being a dictionary key`() {
        let id = DisplayConfigurationID(displays: [
            DisplayID(uuid: "B", index: 0), DisplayID(uuid: "A", index: 1),
        ])

        #expect(id.codingKey.stringValue == "A#1,B#0")
        #expect(DisplayConfigurationID(codingKey: id.codingKey) == id)
    }

    @Test func `counter ids survive being dictionary keys`() {
        #expect(WindowKey(codingKey: WindowKey(rawValue: 7).codingKey) == WindowKey(rawValue: 7))
        #expect(MemberID(codingKey: MemberID(rawValue: 8).codingKey) == MemberID(rawValue: 8))
        #expect(ZoneID(codingKey: ZoneID(rawValue: 9).codingKey) == ZoneID(rawValue: 9))
    }

    @Test func `a key that is not an id is refused`() {
        #expect(WindowKey(codingKey: IdentifierCodingKey("seven")) == nil)
        #expect(DisplayID(codingKey: IdentifierCodingKey("no-index")) == nil)
    }
}
