import KokoCore
import Testing

struct VariantMirrorTests {
    /// A repeated number is a broken invariant, not a reason to trap on every
    /// state write: the mirror pairs the number with the workspace whose
    /// definitions `variantDefinitions` keeps, the last one.
    @Test func `two workspaces with one number keep the last as its owner, as the definitions do`() {
        var state = Fixtures.launchedState()
        state.workspaces[0].number = 1
        var second = Workspace(
            id: WorkspaceID(rawValue: 2), number: 1, name: "Workspace 2",
            arrangements: [state.currentConfiguration: Arrangement(zoneLayout: nil, placements: [:])])
        second.variants[0].name = "Second"
        state.workspaces.append(second)

        let mirror = VariantMirror(state)

        #expect(mirror.owners == [1: WorkspaceID(rawValue: 2)])
        #expect(mirror.definitions[1]?.map(\.name) == ["Second"])
        #expect(state.invariantViolations().map(\.invariant) == [.numbersUniqueAndInRange])
    }
}
