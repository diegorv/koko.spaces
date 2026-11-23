import Foundation

/// Who may use the command socket.
package enum CommandPeer {
    /// Only the user koko runs as: the server closes a connection whose peer
    /// uid (`getpeereid`) is any other.
    package static func isAllowed(peerUID: uid_t, serverUID: uid_t) -> Bool {
        peerUID == serverUID
    }
}
