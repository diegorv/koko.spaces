extension WorkspaceState {
    /// The `reorderWorkspace` rule (⌃⌥⌘→, ⌃⌥⌘←): the workspace the target
    /// display shows (`targetWorkspace`) with number n takes n + 1 (n − 1
    /// for `.left`), by `renumberWorkspace`. n = 9 with `.right` announces
    /// "Already last", n = 1 with `.left` "Already first", and a workspace
    /// with no number "<name> has no number", changing nothing. A target
    /// display that shows nothing changes nothing.
    mutating func reorderWorkspace(_ direction: ReorderDirection) -> [Effect] {
        guard let workspace = targetWorkspace else { return [] }
        guard let old = workspace.number else { return [.announce("\(workspace.name) has no number")] }
        let new = direction == .right ? old + 1 : old - 1
        guard AppRule.numbers.contains(new) else {
            return [.announce(direction == .right ? "Already last" : "Already first")]
        }
        return renumberWorkspace(workspace.id, to: new)
    }

    /// The `renumberWorkspace` rule (`koko renumber`, and the reorder's): the
    /// workspace `id` takes `new`. The workspace holding `new` takes the old
    /// number, or none when the workspace had none (the MVP 05 rule); when
    /// none holds it, no other workspace changes. A name that is the default
    /// for the old number ("Workspace 2", or "Workspace 10" and up with no
    /// number) becomes the default for the new one: "Workspace n", or the
    /// lowest free "Workspace 10" and up for a workspace left with no number,
    /// so two default names exchange. A name the owner gave is kept.
    /// `workspaces` is sorted by number again, the
    /// unnumbered ones last in their order. An unknown workspace, its own
    /// number or one outside 1-9 changes nothing.
    ///
    /// The core's copies of the app rules and of every profile's preferred
    /// displays follow (`AppRule.renumbered`, `DisplayProfile.renumbered`);
    /// the Engine renumbers the settings' own lists the same way in the same
    /// step and sends them back with `appRulesChanged` and
    /// `displayProfilesChanged`. The variants follow the workspace, as the settings'
    /// copy is rebuilt from the state by number.
    ///
    /// Nothing moves: the desk, the members and the placements stay, and the
    /// only effect is the announce, "<name> is now <n>" for the workspace
    /// and, when another held the number, " · <name> is now <n>" or
    /// " · <name> now has no number" for the other, each named as before.
    mutating func renumberWorkspace(_ id: WorkspaceID, to new: Int) -> [Effect] {
        guard AppRule.numbers.contains(new), let workspace = workspaces.first(where: { $0.id == id }),
            workspace.number != new
        else { return [] }
        let old = workspace.number
        let other = workspaces.first { $0.number == new }
        renumber(workspace.id, to: new)
        if let other { renumber(other.id, to: old) }
        appRules = AppRule.renumbered(appRules, from: old, to: new)
        displayProfiles = DisplayProfile.renumbered(displayProfiles, from: old, to: new)
        let numbered = workspaces.filter { $0.number != nil }.sorted { ($0.number ?? 0) < ($1.number ?? 0) }
        workspaces = numbered + workspaces.filter { $0.number == nil }
        let otherLine = other.map { other in
            old.map { "\(other.name) is now \($0)" } ?? "\(other.name) now has no number"
        }
        let announce = ["\(workspace.name) is now \(new)"] + (otherLine.map { [$0] } ?? [])
        return [.announce(announce.joined(separator: " · "))]
    }

    /// Gives the workspace `id` the number `number`, and the default name
    /// for it when its name is the default for its old number.
    private mutating func renumber(_ id: WorkspaceID, to number: Int?) {
        guard let index = workspaces.firstIndex(where: { $0.id == id }) else { return }
        if Self.isDefaultName(workspaces[index].name, number: workspaces[index].number) {
            workspaces[index].name = newWorkspaceName(number: number)
        }
        workspaces[index].number = number
    }

    /// "Workspace n" for number n; "Workspace k" with k from 10 up for no
    /// number, as `newWorkspaceName` gives them.
    private static func isDefaultName(_ name: String, number: Int?) -> Bool {
        if let number { return name == "Workspace \(number)" }
        guard let k = Int(name.dropFirst("Workspace ".count)) else { return false }
        return k >= 10 && name == "Workspace \(k)"
    }
}
