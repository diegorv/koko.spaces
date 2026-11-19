import Darwin
import KokoCore
import KokoPlatform
import Testing

struct BootSessionReaderTests {

    /// The id is the uuid's first 8 bytes read big-endian, so the same boot
    /// gives the same id at every launch.
    @Test func `a uuid string gives the same id every time`() {
        let uuid = "4A927608-0DEA-4999-A869-C9DB7D303236"
        #expect(BootSessionReader.id(fromUUIDString: uuid) == BootSessionID(rawValue: 0x4A92_7608_0DEA_4999))
        #expect(BootSessionReader.id(fromUUIDString: uuid) == BootSessionReader.id(fromUUIDString: uuid))
    }

    @Test func `a uuid whose first byte has the top bit set gives a negative id`() {
        let uuid = "CA927608-0DEA-4999-A869-C9DB7D303236"
        #expect(BootSessionReader.id(fromUUIDString: uuid) == BootSessionID(rawValue: -3_849_884_954_483_078_759))
    }

    @Test func `two different uuids give different ids`() {
        let first = BootSessionReader.id(fromUUIDString: "4A927608-0DEA-4999-A869-C9DB7D303236")
        let second = BootSessionReader.id(fromUUIDString: "9F0C2B71-5E3D-4A88-B1F2-0C6A7E9D4B15")
        #expect(first != nil)
        #expect(second != nil)
        #expect(first != second)
    }

    @Test(arguments: ["", "not a uuid", "4A927608-0DEA-4999-A869", "4A927608-0DEA-4999-A869-C9DB7D30323G"])
    func `a malformed string gives nil`(string: String) {
        #expect(BootSessionReader.id(fromUUIDString: string) == nil)
    }

    @Test func `the current boot session is the same non-zero id on two calls`() {
        let first = BootSessionReader.current()
        let second = BootSessionReader.current()
        #expect(first != BootSessionID(rawValue: 0))
        #expect(first == second)
    }

    /// Pins the source: the old `kern.boottime` reader also gave a stable non-zero id.
    @Test func `the current boot session comes from kern.bootsessionuuid`() throws {
        var buffer = [UInt8](repeating: 0, count: 64)
        var size = buffer.count
        try #require(sysctlbyname("kern.bootsessionuuid", &buffer, &size, nil, 0) == 0)
        let string = String(decoding: buffer.prefix { $0 != 0 }, as: UTF8.self)
        #expect(BootSessionReader.current() == BootSessionReader.id(fromUUIDString: string))
    }
}
