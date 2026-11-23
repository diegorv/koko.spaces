import Foundation
import KokoCore
import Testing

struct FocusBorderSettingsTests {

    @Test(arguments: [
        (
            raw: "#FF8000" as (any Sendable)?,
            expected: FocusBorderSettings.Color(red: 1, green: 128 / 255, blue: 0, alpha: 1)
        ),
        (raw: "#FF800033", expected: FocusBorderSettings.Color(red: 1, green: 128 / 255, blue: 0, alpha: 51 / 255)),
        (raw: "#ff8000", expected: FocusBorderSettings.Color(red: 1, green: 128 / 255, blue: 0, alpha: 1)),
        (raw: "#00000000", expected: FocusBorderSettings.Color(red: 0, green: 0, blue: 0, alpha: 0)),
    ])
    func `a #RRGGBB or #RRGGBBAA string becomes the border colour`(
        raw: (any Sendable)?, expected: FocusBorderSettings.Color
    ) {
        #expect(FocusBorderSettings.color(fromDefaultsValue: raw) == expected)
    }

    @Test(arguments: [
        nil as (any Sendable)?, "FF8000", "#FF80", "#FF8000F", "#GG8000", "#+F8000", "red", "", "#",
        NSNumber(value: 0xFF8000),
    ])
    func `no value, garbage or a non-string value is no colour`(raw: (any Sendable)?) {
        #expect(FocusBorderSettings.color(fromDefaultsValue: raw) == nil)
    }

    @Test(arguments: [
        (raw: nil as (any Sendable)?, expected: 6.0),
        (raw: NSNumber(value: 8), expected: 8.0),
        (raw: NSNumber(value: 2.5), expected: 2.5),
        (raw: "8", expected: 8.0),
        (raw: NSNumber(value: 0), expected: 6.0),
        (raw: NSNumber(value: -3), expected: 6.0),
        (raw: "-3", expected: 6.0),
        (raw: "abc", expected: 6.0),
        (raw: "nan", expected: 6.0),
        (raw: "inf", expected: 6.0),
    ])
    func `a defaults value becomes the border width and anything not a positive number counts as 6`(
        raw: (any Sendable)?, expected: Double
    ) {
        #expect(FocusBorderSettings.width(fromDefaultsValue: raw) == expected)
    }

    @Test func `the default colour is #C4A7E7`() {
        #expect(FocusBorderSettings.defaultColor == FocusBorderSettings.color(fromDefaultsValue: "#C4A7E7"))
    }

    @Test(arguments: [
        (width: 4.0, isValid: true), (width: 0.5, isValid: true), (width: 100, isValid: true),
        (width: 0, isValid: false), (width: -3, isValid: false), (width: .nan, isValid: false),
        (width: .infinity, isValid: false),
    ])
    func `only a finite positive width is a width the field takes`(width: Double, isValid: Bool) {
        #expect(FocusBorderSettings.isValidWidth(width) == isValid)
    }
}
