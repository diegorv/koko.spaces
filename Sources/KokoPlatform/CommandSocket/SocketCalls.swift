import Foundation

/// The POSIX calls the command socket's server and client share.
enum SocketCalls {
    /// Writes all of `data`, retrying on `EINTR`; false on any other error,
    /// a timeout included.
    static func writeAll(_ data: Data, to fd: Int32) -> Bool {
        data.withUnsafeBytes { bytes in
            var offset = 0
            while offset < bytes.count {
                let written = write(fd, bytes.baseAddress.map { $0 + offset }, bytes.count - offset)
                if written < 0 && errno == EINTR { continue }
                guard written > 0 else { return false }
                offset += written
            }
            return true
        }
    }

    /// Sets `SO_NOSIGPIPE`, so a write to a closed peer fails with `EPIPE`
    /// and does not kill the process.
    static func setNoSigPipe(_ fd: Int32) {
        var on: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &on, socklen_t(MemoryLayout<Int32>.size))
    }

    /// Sets `SO_RCVTIMEO` or `SO_SNDTIMEO`, so a blocking call gives up after `timeout`.
    static func setTimeout(_ fd: Int32, option: Int32, _ timeout: Duration) {
        let (seconds, attoseconds) = timeout.components
        var value = timeval(tv_sec: Int(seconds), tv_usec: Int32(attoseconds / 1_000_000_000_000))
        setsockopt(fd, SOL_SOCKET, option, &value, socklen_t(MemoryLayout<timeval>.size))
    }

    /// The text of the last `errno`, for logs.
    static func errorText(_ code: Int32) -> String {
        String(cString: strerror(code))
    }
}
