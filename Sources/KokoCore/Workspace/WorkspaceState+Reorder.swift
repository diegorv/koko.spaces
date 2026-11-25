extension WorkspaceState {
    /// The `reorderWorkspace` rule (⌃⌥⌘→, ⌃⌥⌘←): the workspace the target
    /// display shows (`targetWorkspace`) with number n takes n + 1 (n − 1
    /// for `.left`). The workspace holding that number takes n; when none
    /// holds it, no other workspace changes. A name that is the default for
    /// the old number ("Workspace 2") becomes the default for the new one;
    /// a name the owner gave is kept. `workspaces` is sorted by number again,
    /// the unnumbered ones last in their order.
    ///
    /// The core's copies of the app rules and preferred displays exchange
    /// the two numbers too, a free number's entries included, so nothing is
    /// lost; the Engine exchanges the settings' own lists the same way in the
    /// same step and sends them back with `appRulesChanged`. The variants follow
    /// the workspace, as the settings' copy is rebuilt from the state by number.
    ///
    /// Nothing moves: the desk, the members and the placements stay, and the
    /// only effect is the announce, "<name> is now <n>" for the workspace
    /// and, after an exchange, " · <name> is now <n>" for the other, each
    /// named as before the reorder. n = 9 with `.right` announces "Already
    /// last", n = 1 with `.left` "Already first", and a workspace with no
    /// number "<name> has no number", changing nothing. A target display
    /// that shows nothing changes nothing.
    mutating func reorderWorkspace(_ direction: ReorderDirection) -> [Effect] {
        guard let workspace = targetWorkspace else { return [] }
        guard let old = workspace.number else { return [.announce("\(workspace.name) has no number")] }
        let new = direction == .right ? old + 1 : old - 1
        guard AppRule.numbers.contains(new) else {
            return [.announce(direction == .right ? "Already last" : "Already first")]
        }
        let other = workspaces.first { $0.number == new }
        renumber(workspace.id, to: new)
        if let other { renumber(other.id, to: old) }
        let exchanged = { (number: Int) in number == old ? new : number == new ? old : number }
        appRules = appRules.map { AppRule(app: $0.app, workspace: exchanged($0.workspace)) }
        preferredDisplays = Dictionary(uniqueKeysWithValues: preferredDisplays.map { (exchanged($0.key), $0.value) })
        let numbered = workspaces.filter { $0.number != nil }.sorted { ($0.number ?? 0) < ($1.number ?? 0) }
        workspaces = numbered + workspaces.filter { $0.number == nil }
        let announce =
            ["\(workspace.name) is now \(new)"] + (other.map { ["\($0.name) is now \(old)"] } ?? [])
        return [.announce(announce.joined(separator: " · "))]
    }

    /// Gives the workspace `id` the number `number`, and the default name
    /// for it when its name is the default for its old number.
    private mutating func renumber(_ id: WorkspaceID, to number: Int) {
        guard let index = workspaces.firstIndex(where: { $0.id == id }) else { return }
        if let old = workspaces[index].number, workspaces[index].name == "Workspace \(old)" {
            workspaces[index].name = "Workspace \(number)"
        }
        workspaces[index].number = number
    }
}
