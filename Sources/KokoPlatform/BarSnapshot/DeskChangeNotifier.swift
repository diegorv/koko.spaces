/// Tells the status bar that `snapshot.json` holds a new desk (SW-15,
/// ADR-0009). The live implementation posts a distributed notification; a
/// fake counts the posts.
@MainActor
package protocol DeskChangeNotifier: AnyObject {
    func post()
}
