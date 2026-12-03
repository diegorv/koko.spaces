import Foundation

// The definitions in settings are keyed by number. Record the workspace identities with the confirmed
// copy so a number exchange cannot move an independently edited definition to another workspace.
package struct VariantMirror: Codable, Equatable, Sendable {
    package var owners: [Int: WorkspaceID]
    package var definitions: [Int: [VariantDefinition]]

    package init(owners: [Int: WorkspaceID] = [:], definitions: [Int: [VariantDefinition]]) {
        self.owners = owners
        self.definitions = definitions
    }

    /// A number two workspaces share (a broken invariant) is owned by the
    /// last of them, whose definitions `variantDefinitions` keeps.
    package init(_ state: WorkspaceState) {
        owners = Dictionary(
            state.workspaces.compactMap { w in w.number.map { ($0, w.id) } }, uniquingKeysWith: { _, last in last })
        definitions = state.variantDefinitions
    }

    package struct Reconciliation: Sendable {
        package var edits: [Int: [VariantDefinition]]
        package var archive: Bool
        package var ambiguousNumbers: [Int]
    }

    /// Compare only the entries the two files mirror. Other settings and runtime-only arrangements stay intact.
    package func reconcile(base: VariantMirror?, settings: [Int: [VariantDefinition]]) -> Reconciliation {
        guard let base else {
            return Reconciliation(edits: settings, archive: settings != definitions, ambiguousNumbers: [])
        }
        var result = Reconciliation(edits: [:], archive: false, ambiguousNumbers: [])
        for number in Set(settings.keys).union(definitions.keys).union(base.definitions.keys).sorted() {
            let disk = settings[number]
            guard disk != definitions[number], disk != base.definitions[number] else { continue }
            result.archive = true
            if owners[number] == base.owners[number] {
                result.edits[number] = disk
            } else {
                result.ambiguousNumbers.append(number)
            }
        }
        return result
    }
}

/// Saved atomically alongside the runtime arrangements. A settings receipt with the same identifier
/// proves this intent reached disk even if the app stopped before another runtime write.
package struct VariantMirrorIntent: Codable, Equatable, Sendable {
    package let base: VariantMirror
    package let id: UUID

    package init(base: VariantMirror, id: UUID) {
        self.base = base
        self.id = id
    }
}
