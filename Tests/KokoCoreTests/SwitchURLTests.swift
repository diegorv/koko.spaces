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
}
