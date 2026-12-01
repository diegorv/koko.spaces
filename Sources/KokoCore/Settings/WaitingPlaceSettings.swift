/// The times that drive waiting places, from the `settings.json` keys
/// `waitingPlaceSeconds` and `provisionalPlaceSeconds`, which have no
/// Settings window row. Read once at launch.
package struct WaitingPlaceSettings: Equatable, Sendable {
    package static let defaultWaitingPlaceSeconds: Double = 600
    package static let defaultProvisionalPlaceSeconds: Double = 30
    /// The most a time key may hold: one day. `Duration.seconds` traps on a
    /// huge value such as 1e300, and no real time needs more.
    package static let maximumSeconds: Double = 86_400

    /// How long a waiting place is valid after its quit, or after the
    /// launch observation for a place known at launch.
    package let waitingPlaceSeconds: Double
    /// How long after its close a provisional place whose process still
    /// runs is kept.
    package let provisionalPlaceSeconds: Double

    /// A value `isValid` refuses is the key's default, so a value read here
    /// never traps when it becomes a `Duration`.
    package init(
        waitingPlaceSeconds: Double = defaultWaitingPlaceSeconds,
        provisionalPlaceSeconds: Double = defaultProvisionalPlaceSeconds
    ) {
        self.waitingPlaceSeconds =
            Self.isValid(waitingPlaceSeconds) ? waitingPlaceSeconds : Self.defaultWaitingPlaceSeconds
        self.provisionalPlaceSeconds =
            Self.isValid(provisionalPlaceSeconds) ? provisionalPlaceSeconds : Self.defaultProvisionalPlaceSeconds
    }

    /// Finite, not negative and at most `cap`; the decoder reads any other
    /// value as the key's default.
    package static func isValid(_ value: Double, atMost cap: Double = maximumSeconds) -> Bool {
        value.isFinite && value >= 0 && value <= cap
    }

    package var validity: Duration { .seconds(waitingPlaceSeconds) }
    package var provisionalWindow: Duration { .seconds(provisionalPlaceSeconds) }

    /// The event log's text for `setWaitingPlaceSettings`.
    package var logText: String {
        "waitingPlaceSeconds \(waitingPlaceSeconds) provisionalPlaceSeconds \(provisionalPlaceSeconds)"
    }
}
