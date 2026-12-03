import Foundation

/// One day file of the event log as `koko log` reads it: its name and its
/// bytes, or why it could not be read, so one unreadable file does not hide
/// the others.
package struct EventLogDayFile: Sendable {
    package let name: String
    package let contents: Result<Data, any Error>

    package init(name: String, contents: Result<Data, any Error>) {
        self.name = name
        self.contents = contents
    }
}
