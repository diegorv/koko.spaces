import Foundation
import KokoCore
import Testing

struct SwitchURLTests {

    @Test(arguments: [
        (url: "koko://switch?number=1", expected: 1 as Int?),
        (url: "koko://switch?number=9", expected: 9),
        (url: "KOKO://Switch?number=4", expected: 4),
        (url: "koko://switch?number=0", expected: nil),
        (url: "koko://switch?number=10", expected: nil),
        (url: "koko://switch?number=-1", expected: nil),
        (url: "koko://switch", expected: nil),
        (url: "koko://switch?other=1", expected: nil),
        (url: "koko://switch?number=", expected: nil),
        (url: "koko://switch?number=abc", expected: nil),
        (url: "koko://other?number=1", expected: nil),
        (url: "http://switch?number=1", expected: nil),
        (url: "koko://switch/extra?number=1", expected: nil),
        (url: "koko://switch/?number=1", expected: nil),
    ])
    func `a switch URL gives its workspace number, and anything else gives nil`(url: String, expected: Int?) throws {
        let url = try #require(URL(string: url))

        #expect(SwitchURL.number(in: url) == expected)
    }

    private static let uuid = "D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21"

    /// A raw `#` starts the URL's fragment, so the key's `#` is sent as `%23`.
    @Test(arguments: [
        (url: "koko://switch?number=2&display=\(uuid)%231", expected: DisplayID(uuid: uuid, index: 1) as DisplayID?),
        (url: "koko://switch?display=\(uuid)%230&number=2", expected: DisplayID(uuid: uuid, index: 0)),
        (url: "koko://switch?number=2&display=\(uuid)#1", expected: nil),
        (url: "koko://switch?number=2&display=\(uuid)", expected: nil),
        (url: "koko://switch?number=2&display=\(uuid)%23x", expected: nil),
        (url: "koko://switch?number=2&display=\(uuid)%23", expected: nil),
        (url: "koko://switch?number=2&display=", expected: nil),
        (url: "koko://switch?number=2", expected: nil),
    ])
    func `a switch URL's display key gives that display, and a raw #, a malformed key or none gives nil`(
        url: String, expected: DisplayID?
    ) throws {
        let url = try #require(URL(string: url))

        #expect(SwitchURL.number(in: url) == 2)
        #expect(SwitchURL.display(in: url) == expected)
    }
}
