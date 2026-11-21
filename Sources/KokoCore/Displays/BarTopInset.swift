import Foundation

/// The `barTopInset` defaults key (ADR-0009) as points, copied into
/// `UserSettings` on the first launch.
package enum BarTopInset {
    /// `defaults write <domain> barTopInset 54` without a type flag stores the
    /// string "54", so a numeric string counts as well as a number. Anything
    /// else, NaN and infinity included, counts as 0. A negative value passes
    /// through: `Frame.insetTop(by:)` clamps it.
    package static func points(fromDefaultsValue raw: Any?) -> Double {
        let value = (raw as? NSNumber)?.doubleValue ?? (raw as? String).flatMap(Double.init) ?? 0
        return value.isFinite ? value : 0
    }
}
