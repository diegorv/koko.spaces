/// One run of macOS from boot to shutdown, identified by the kernel boot time
/// in microseconds. Live bindings recorded in another boot session are invalid.
package struct BootSessionID: Hashable, Sendable {
    package let rawValue: Int64

    package init(rawValue: Int64) {
        self.rawValue = rawValue
    }
}

/// Encoded as the raw value alone, so the runtime state reads `1`, not `{"rawValue": 1}`.
extension BootSessionID: Codable {
    package init(from decoder: any Decoder) throws {
        try self.init(rawValue: decoder.singleValueContainer().decode(Int64.self))
    }

    package func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}
