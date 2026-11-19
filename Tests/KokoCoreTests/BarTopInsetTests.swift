import Foundation
import KokoCore
import Testing

struct BarTopInsetTests {

    @Test(arguments: [
        (raw: nil as (any Sendable)?, expected: 0.0),
        (raw: NSNumber(value: 54), expected: 54.0),
        (raw: NSNumber(value: 54.5), expected: 54.5),
        (raw: "54", expected: 54.0),
        (raw: "abc", expected: 0.0),
        (raw: "nan", expected: 0.0),
        (raw: NSNumber(value: -20), expected: -20.0),
    ])
    func `a defaults value becomes points and anything not a number counts as 0`(
        raw: (any Sendable)?, expected: Double
    ) {
        #expect(BarTopInset.points(fromDefaultsValue: raw) == expected)
    }
}
