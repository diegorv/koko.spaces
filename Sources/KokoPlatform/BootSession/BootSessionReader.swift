import Darwin
import Foundation
import KokoCore
import OSLog

/// Reads the boot session from the kernel's boot session uuid (`kern.bootsessionuuid`),
/// which changes only on a real boot. `kern.boottime` is not used: macOS adjusts it
/// while the Mac runs, so one boot would read as several.
package enum BootSessionReader {
    private static let logger = Logger(subsystem: "dev.diegorv.koko-spaces", category: "boot-session")

    /// The current boot session. If the kernel does not answer or its answer is not a uuid,
    /// the id is 0, which a real boot session never gives, so old bindings are treated as invalid.
    package static func current() -> BootSessionID {
        var buffer = [UInt8](repeating: 0, count: 64)
        var size = buffer.count
        guard sysctlbyname("kern.bootsessionuuid", &buffer, &size, nil, 0) == 0 else {
            logger.error("kern.bootsessionuuid unreadable, errno \(errno, privacy: .public)")
            return BootSessionID(rawValue: 0)
        }
        let string = String(decoding: buffer.prefix { $0 != 0 }, as: UTF8.self)
        guard let id = id(fromUUIDString: string) else {
            logger.error("kern.bootsessionuuid is not a uuid: \(string, privacy: .public)")
            return BootSessionID(rawValue: 0)
        }
        return id
    }

    /// The boot session id of a uuid string: its first 8 bytes read big-endian, so it
    /// fits the `Int64` the runtime state stores. Nil when the string is not a uuid.
    package static func id(fromUUIDString string: String) -> BootSessionID? {
        guard let uuid = UUID(uuidString: string) else { return nil }
        let bytes = uuid.uuid
        let high = [bytes.0, bytes.1, bytes.2, bytes.3, bytes.4, bytes.5, bytes.6, bytes.7]
        let value = high.reduce(UInt64(0)) { $0 << 8 | UInt64($1) }
        return BootSessionID(rawValue: Int64(bitPattern: value))
    }
}
