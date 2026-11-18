/// One run of macOS from boot to shutdown, identified by the kernel boot time
/// in microseconds. Live bindings recorded in another boot session are invalid.
package struct BootSessionID: Hashable, Sendable {
    package let rawValue: Int64

    package init(rawValue: Int64) {
        self.rawValue = rawValue
    }
}
