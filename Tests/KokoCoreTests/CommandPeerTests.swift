import Foundation
import KokoCore
import Testing

struct CommandPeerTests {
    @Test(arguments: [(uid_t(501), uid_t(501), true), (502, 501, false), (0, 501, false), (501, 0, false)])
    func `only the server's own uid is let in`(peer: uid_t, server: uid_t, isAllowed: Bool) {
        #expect(CommandPeer.isAllowed(peerUID: peer, serverUID: server) == isAllowed)
    }
}
