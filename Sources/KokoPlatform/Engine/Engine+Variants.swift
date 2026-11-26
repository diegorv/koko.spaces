import KokoCore

extension Engine {
    /// The `settings.json` copy of the variants follows the runtime state,
    /// the truth while koko runs: once launched, after an event that changes
    /// any numbered workspace's variant names or current zones (New, Rename
    /// and Delete, a template choice, a divider move, a display change, a
    /// workspace created or deleted), `settings.variants` takes the new
    /// definitions and they are written. Nothing is written before the
    /// launch, so the copy is read back before koko ever replaces it.
    func updateVariantDefinitions() -> Bool {
        guard state.isLaunched else { return false }
        let definitions = state.variantDefinitions
        guard definitions != settings.variants else { return false }
        settings.variants = definitions
        return true
    }

    /// The workspace shown on the build display and that display; nil
    /// outside build mode.
    private var buildWorkspace: (workspace: Workspace, display: DisplayID)? {
        guard state.desk.view == .building, let build = state.desk.buildDisplay,
            let workspace = state.shownWorkspace(on: build)
        else { return nil }
        return (workspace, build)
    }

    /// "New variant…": opens the name prompt for a copy of the active
    /// variant of the workspace on the build display, in place of another
    /// open prompt; does nothing outside build mode or with nine variants.
    package func openNewVariant() {
        guard let (workspace, _) = buildWorkspace, workspace.variants.count < Workspace.maximumVariants else { return }
        closePrompts()
        isNamingVariant = true
    }

    /// Sends `addVariant` named `name` for the build display and closes the
    /// prompt. A name the workspace refuses (blank, or another variant's,
    /// ignoring case) leaves the prompt open and sends nothing, as does a
    /// call while no new-variant prompt is open.
    package func confirmNewVariant(named name: String) {
        guard isNamingVariant, let (workspace, display) = buildWorkspace,
            workspace.variants.count < Workspace.maximumVariants, workspace.refusal(forVariantName: name) == nil
        else { return }
        send(.addVariant(named: name, on: display))
        isNamingVariant = false
    }

    /// Closes the new-variant prompt without adding anything.
    package func cancelNewVariant() {
        isNamingVariant = false
    }

    /// A variant's Rename…: opens the name prompt for the variant at
    /// `index` of the workspace on the build display, pre-filled with its
    /// name, in place of another open prompt; does nothing outside build
    /// mode or for an index with no variant.
    package func openRenameVariant(_ index: Int) {
        guard let (workspace, _) = buildWorkspace, workspace.variants.indices.contains(index) else { return }
        closePrompts()
        renamingVariant = index
    }

    /// Sends `renameVariant` for the variant being renamed and closes the
    /// prompt. A name the workspace refuses leaves the prompt open and sends
    /// nothing; the variant's own name in another case is allowed.
    package func confirmRenameVariant(to name: String) {
        guard let index = renamingVariant, let (workspace, display) = buildWorkspace,
            workspace.variants.indices.contains(index), workspace.refusal(forVariantName: name, renaming: index) == nil
        else { return }
        send(.renameVariant(index, to: name, on: display))
        renamingVariant = nil
    }

    /// Closes the variant's rename prompt without renaming anything.
    package func cancelRenameVariant() {
        renamingVariant = nil
    }

    /// Closes every prompt the Engine holds, before another one opens.
    func closePrompts() {
        renaming = nil
        isNamingTemplate = false
        renamingTemplate = nil
        isNamingVariant = false
        renamingVariant = nil
    }
}
