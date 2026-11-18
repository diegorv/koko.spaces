import Darwin
import KokoCore
import OSLog

/// Reads the boot session from the kernel boot time.
package enum BootSessionReader {
    private static let logger = Logger(subsystem: "dev.diegorv.koko-spaces", category: "boot-session")

    /// The current boot session. If the kernel does not answer, the id is 0,
    /// which no recorded boot session matches, so old bindings are treated as invalid.
    package static func current() -> BootSessionID {
        var bootTime = timeval()
        var size = MemoryLayout<timeval>.size
        guard sysctlbyname("kern.boottime", &bootTime, &size, nil, 0) == 0 else {
            logger.error("kern.boottime unreadable, errno \(errno, privacy: .public)")
            return BootSessionID(rawValue: 0)
        }
        return BootSessionID(rawValue: Int64(bootTime.tv_sec) * 1_000_000 + Int64(bootTime.tv_usec))
    }
}
