import KokoCore

extension Engine {
    /// Sends the event of the menu item the user chose, behind every event
    /// sent before it; an item the app handles itself sends nothing.
    package func choose(_ item: StatusMenuModel.Item) {
        guard let action = item.action else { return }
        send(action)
    }

    /// The menu's Save Arrangement: `koko arrangement save` on the path the
    /// Settings window's Save takes (`arrangementReply`), replacing a saved
    /// one without asking and updating the rules of the apps on the desk. The
    /// HUD announces the outcome: the CLI's messages, "Saved the arrangement
    /// of ... in profile ..." and "App rules: ... from the desk", one per
    /// line, the first naming the combination as the screen does
    /// (`combinationTitle`), or the refusal's text.
    package func saveArrangementFromMenu() async {
        let reply = await arrangementReply(app: "", action: .save, isDryRun: false, ifRevision: nil)
        switch reply.outcome {
        case .mutation(let mutation):
            let saved = CommandResolver.savedArrangementLine(state.combinationTitle, profile: state.activeProfile ?? "")
            hud.announce(([saved] + mutation.messages.dropFirst()).joined(separator: "\n"))
        case .failure(let failure, _, _): hud.announce(failure.message)
        case .ping, .state, .templates, .rules, .profiles, .arrangements, .arrangement: break
        }
    }

    /// The menu's Apply Saved Arrangement: `koko arrangement apply` for the
    /// connected combination, on the path the Settings window's Apply takes
    /// (`changeArrangement`). The windows moving is the outcome, so the HUD
    /// announces only a refusal's text.
    package func applyArrangementFromMenu() async {
        if let refusal = await changeArrangement(.apply(combination: nil)) { hud.announce(refusal) }
    }
}
