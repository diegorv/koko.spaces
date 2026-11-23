import Foundation
import KokoPlatform
import Testing

struct CommandSocketPathTests {
    @Test func `the socket is in its own folder in koko's support folder`() {
        let path = CommandSocketPath(bundleID: "dev.diegorv.koko-spaces")

        let support = URL.applicationSupportDirectory.appending(
            path: "dev.diegorv.koko-spaces", directoryHint: .isDirectory)
        #expect(path.url == support.appending(path: "socket/koko.sock"))
        #expect(path.folder.path == support.appending(path: "socket").path)
        #expect(CommandSocketPath(folder: URL(filePath: "/tmp/k/")).path == "/tmp/k/socket/koko.sock")
    }

    /// A path of exactly `length` bytes: "/", the folder name, then "/socket/koko.sock".
    private func path(length: Int) -> CommandSocketPath {
        CommandSocketPath(folder: URL(filePath: "/" + String(repeating: "a", count: length - 18) + "/"))
    }

    @Test func `a path longer than 103 bytes is refused`() {
        #expect(path(length: 103).path.utf8.count == 103)
        #expect(!path(length: 103).isTooLong)
        #expect(path(length: 104).isTooLong)
        #expect(path(length: 104).withAddress { _, _ in true } == nil)
        #expect(path(length: 103).withAddress { _, _ in true } == true)
    }
}
