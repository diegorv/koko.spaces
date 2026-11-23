import Foundation

/// Where the command socket lives: `<koko's support folder>/socket/koko.sock`,
/// in a folder of its own so its mode can be 0700 (ADR-0013). The app and the
/// `koko` binary both build it, so they agree on the path.
package struct CommandSocketPath: Equatable, Sendable {
    /// The longest path `sun_path` holds: 104 bytes less the terminating NUL.
    package static let maxLength = 103

    /// The socket file.
    package let url: URL

    /// `folder` is koko's own Application Support folder.
    package init(folder: URL) {
        url = folder.appending(path: "socket", directoryHint: .isDirectory).appending(path: "koko.sock")
    }

    /// The socket for `bundleID` in the user's Application Support folder, as
    /// `LiveRuntimeStateFile(bundleID:)` finds `state.json`.
    package init(bundleID: String) {
        self.init(folder: URL.applicationSupportDirectory.appending(path: bundleID, directoryHint: .isDirectory))
    }

    /// The `socket/` folder, which holds only the socket.
    package var folder: URL { url.deletingLastPathComponent() }

    /// The socket file's path, for messages and file calls.
    package var path: String { url.path(percentEncoded: false) }

    /// True when the path's file-system representation does not fit `sun_path`.
    package var isTooLong: Bool { withAddress { _, _ in () } == nil }

    /// Calls `body` with the socket's `sockaddr_un`, for `bind` and
    /// `connect`; nil, without calling it, when the path is too long.
    package func withAddress<Result>(_ body: (UnsafePointer<sockaddr>, socklen_t) -> Result) -> Result? {
        url.withUnsafeFileSystemRepresentation { fileSystemPath -> Result? in
            guard let fileSystemPath else { return nil }
            let length = strlen(fileSystemPath)
            guard length <= Self.maxLength else { return nil }
            var address = sockaddr_un()
            address.sun_len = UInt8(MemoryLayout<sockaddr_un>.size)
            address.sun_family = sa_family_t(AF_UNIX)
            withUnsafeMutableBytes(of: &address.sun_path) { bytes in
                bytes.copyMemory(from: UnsafeRawBufferPointer(start: fileSystemPath, count: length))
            }
            return withUnsafePointer(to: &address) { pointer in
                pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                    body($0, socklen_t(MemoryLayout<sockaddr_un>.size))
                }
            }
        }
    }
}
