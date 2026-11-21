import Foundation

/// The `focusBorderColor` and `focusBorderWidth` values: the defaults keys
/// copied into `UserSettings` on the first launch, and the same rules for
/// the values in `settings.json`.
package enum FocusBorderSettings {
    /// An sRGB colour, each component from 0 to 1.
    package struct Color: Equatable, Sendable {
        package var red: Double
        package var green: Double
        package var blue: Double
        package var alpha: Double

        package init(red: Double, green: Double, blue: Double, alpha: Double) {
            self.red = red
            self.green = green
            self.blue = blue
            self.alpha = alpha
        }
    }

    /// The width when the key is unset or not a positive number.
    package static let defaultWidth = 4.0

    /// A `#RRGGBB` or `#RRGGBBAA` string, in either case; nil, meaning no
    /// border, for anything else.
    package static func color(fromDefaultsValue raw: Any?) -> Color? {
        guard let string = raw as? String, string.hasPrefix("#") else { return nil }
        let hex = string.dropFirst()
        // `UInt32(_:radix:)` alone would also take a leading sign.
        guard hex.count == 6 || hex.count == 8, hex.allSatisfy(\.isHexDigit), let value = UInt32(hex, radix: 16)
        else { return nil }
        let rgba = hex.count == 6 ? value << 8 | 0xFF : value
        func component(_ shift: UInt32) -> Double { Double(rgba >> shift & 0xFF) / 255 }
        return Color(red: component(24), green: component(16), blue: component(8), alpha: component(0))
    }

    /// Points. `defaults write <domain> focusBorderWidth 6` without a type
    /// flag stores the string "6", so a numeric string counts as well as a
    /// number. Anything that is not a finite positive number counts as
    /// `defaultWidth`.
    package static func width(fromDefaultsValue raw: Any?) -> Double {
        let value = (raw as? NSNumber)?.doubleValue ?? (raw as? String).flatMap(Double.init)
        guard let value, value.isFinite, value > 0 else { return defaultWidth }
        return value
    }
}
