import Foundation

/// What the `koko` binary asks the running app, one request per connection.
package enum CommandRequest: Equatable, Sendable {
    /// Whether koko is running and answering; it needs no trust and no launch.
    case ping
    /// The live read model; it needs no trust and no launch either.
    case state
    /// `koko switch`: the selectors as typed, which only the app can
    /// resolve, since only its loop knows the current desk. `display` nil
    /// means the focused display.
    case `switch`(workspace: String, display: String?, isDryRun: Bool, ifRevision: String?)
    /// `koko move-workspace`: the selectors as typed, as for `switch`;
    /// `display` is required, so it is never the focused display by default.
    case moveWorkspace(workspace: String, display: String, isDryRun: Bool, ifRevision: String?)
    /// `koko swap`: the selectors as typed, as for `move-workspace`, with
    /// `display` required too.
    case swap(workspace: String, display: String, isDryRun: Bool, ifRevision: String?)
    /// `koko send`: the front window of the focused display to `workspace`,
    /// a selector as typed; with `window`, a window key's raw value, that
    /// window instead (`--window`).
    case send(workspace: String, window: Int? = nil, isDryRun: Bool, ifRevision: String?)
    /// `koko zone`: the front window of the focused display to zone
    /// `number`; with `window`, that window, in its own workspace's layout.
    /// `seats` (`--seat`) also seats its app there.
    case zone(number: Int, window: Int? = nil, seats: Bool = false, isDryRun: Bool, ifRevision: String?)
    /// `koko focus`: raise the window with that key's raw value and give
    /// it the keyboard.
    case focus(window: Int, isDryRun: Bool, ifRevision: String?)
    /// `koko focus-display`: the display selector as typed, required; the
    /// focus moves there and no window does.
    case focusDisplay(display: String, isDryRun: Bool, ifRevision: String?)
    /// `koko rename`: `workspace` a selector, `name` as typed; the core trims it.
    case rename(workspace: String, name: String, isDryRun: Bool, ifRevision: String?)
    /// `koko renumber`: `workspace` a selector, `number` the workspace
    /// number it takes, 1-9 from the client; the app refuses any other.
    case renumber(workspace: String, number: Int, isDryRun: Bool, ifRevision: String?)
    /// `koko delete`: `into` the selector of the workspace its windows
    /// join, required; `display` nil means the focused display. `--yes` does
    /// not travel: the client refuses a delete without it.
    case delete(workspace: String, into: String, display: String?, isDryRun: Bool, ifRevision: String?)
    /// `koko show-all`; `off` (`--off`) ends show all instead.
    case showAll(off: Bool = false, isDryRun: Bool, ifRevision: String?)
    /// `koko new`: `name` as typed, nil for "Workspace n"; the core trims
    /// it. `display` nil means the focused display.
    case new(name: String?, display: String?, isDryRun: Bool, ifRevision: String?)
    /// `koko templates`: the built-in templates and the owner's, with their
    /// zones; a read, like `state`.
    case templates
    /// `koko template`: `name` as typed, matched without case once trimmed.
    /// `workspace` a selector as typed, as for `switch`, shown or hidden;
    /// so for every workspace-scoped command below.
    case template(name: String, workspace: String, isDryRun: Bool, ifRevision: String?)
    /// `koko variant`: `variant` a 1-based number or a name, as typed.
    /// `gathers` (`--gather`) also gathers seated apps' windows from hidden
    /// workspaces.
    case variant(variant: String, workspace: String, gathers: Bool = false, isDryRun: Bool, ifRevision: String?)
    /// `koko save`: `name` as typed; the settings trim it. `overwrite`
    /// replaces the zones of the owner's template of that name.
    case save(name: String, overwrite: Bool, workspace: String, isDryRun: Bool, ifRevision: String?)
    /// `koko rules`: the app rules of the settings and the active profile's
    /// preferred displays; a read, like `state`.
    case rules
    /// `koko rule-set`: `app` a bundle id, matched exactly; `workspace` a
    /// selector as typed; `switches` (`--switch`) makes the rule switch a
    /// display to the workspace (`AppRule.switch`).
    case ruleSet(app: String, workspace: String, switches: Bool = false, isDryRun: Bool, ifRevision: String?)
    /// `koko rule-remove`: `app` a bundle id, matched exactly.
    case ruleRemove(app: String, isDryRun: Bool, ifRevision: String?)
    /// `koko prefer`: `workspace` a selector and `slot` a slot of the active
    /// profile, as typed; `slot` nil is `--clear`.
    case prefer(workspace: String, slot: String?, isDryRun: Bool, ifRevision: String?)
    /// `koko variant-add`: `name` as typed; the core trims it.
    case variantAdd(name: String, workspace: String, isDryRun: Bool, ifRevision: String?)
    /// `koko variant-rename`: `variant` a 1-based number or a name, and
    /// `name` the new name, both as typed.
    case variantRename(variant: String, name: String, workspace: String, isDryRun: Bool, ifRevision: String?)
    /// `koko variant-delete`: `variant` a 1-based number or a name, as
    /// typed. `--yes` does not travel, as for `delete`.
    case variantDelete(variant: String, workspace: String, isDryRun: Bool, ifRevision: String?)
    /// `koko seat`: `app` a bundle id, matched exactly; `zone` a 1-based
    /// zone number; `variant` a 1-based number or a name, as typed, nil for
    /// the active variant.
    case seat(app: String, zone: Int, variant: String?, workspace: String, isDryRun: Bool, ifRevision: String?)
    /// `koko unseat`: as `seat`, with no zone.
    case unseat(app: String, variant: String?, workspace: String, isDryRun: Bool, ifRevision: String?)
    /// `koko profile list`: the display profiles of the settings and the
    /// active one; a read, like `rules`.
    case profiles
    /// `koko display-rule list`: the rules of the profile named `profile`,
    /// as typed; a read.
    case displayRules(profile: String)
    /// `koko profile add`, `remove` and `use`, and `koko display-rule add`,
    /// `remove`, `add-uuid` and `rename`.
    case profile(ProfileChange, isDryRun: Bool, ifRevision: String?)
    /// `koko arrangement list`: the saved arrangements of every profile; a
    /// read, like `profiles`.
    case arrangements
    /// `koko arrangement show [<combination>]`: one saved arrangement of the
    /// active profile in full, the connected combination's when nil; a read.
    case arrangementShow(combination: String?)
    /// `koko arrangement save`, `apply` and `remove`.
    case arrangement(ArrangementAction, isDryRun: Bool, ifRevision: String?)

    /// What the server makes of one request line.
    package enum Decoded: Equatable, Sendable {
        case request(CommandRequest)
        /// The line names another protocol; the rest need not decode.
        case protocolMismatch(Int)
        /// Not request JSON: the server closes the connection without a reply.
        case invalid
    }

    /// The request as one line, without its newline: `{"command":"ping","protocol":1}`.
    package func line() throws -> Data { try CommandProtocol.encode(self) }

    /// Decodes `protocol` first, so a request in another protocol gets the
    /// `protocol_mismatch` reply even when nothing else in it decodes.
    package static func decode(line: Data) -> Decoded {
        let decoder = JSONDecoder()
        guard let header = try? decoder.decode(Header.self, from: line) else { return .invalid }
        guard header.protocolVersion == CommandProtocol.version else {
            return .protocolMismatch(header.protocolVersion)
        }
        guard let request = try? decoder.decode(CommandRequest.self, from: line) else { return .invalid }
        return .request(request)
    }

    private struct Header: Decodable {
        let protocolVersion: Int

        private enum CodingKeys: String, CodingKey {
            case protocolVersion = "protocol"
        }
    }
}

extension CommandRequest: Codable {
    private enum CodingKeys: String, CodingKey {
        case bundleId, command, display, gather, ifRevision, into, name, number, off, overwrite, seat, `switch`,
            variant,
            window, workspace, zone, profile, slot, newSlot, nameContains, uuid, combination
        case isDryRun = "dryRun"
        case protocolVersion = "protocol"
    }

    private enum Command: String, Codable {
        case ping, state, `switch`, send, zone, focus, rename, delete, new, templates, template, variant, save, rules,
            prefer, swap, renumber
        case seat, unseat
        case showAll = "show-all"
        case moveWorkspace = "move-workspace"
        case focusDisplay = "focus-display"
        case ruleSet = "rule-set"
        case ruleRemove = "rule-remove"
        case variantAdd = "variant-add"
        case variantRename = "variant-rename"
        case variantDelete = "variant-delete"
        case profileList = "profile-list"
        case profileAdd = "profile-add"
        case profileRemove = "profile-remove"
        case profileUse = "profile-use"
        case displayRuleList = "display-rule-list"
        case displayRuleAdd = "display-rule-add"
        case displayRuleRemove = "display-rule-remove"
        case displayRuleAddUUID = "display-rule-add-uuid"
        case displayRuleRename = "display-rule-rename"
        case arrangementList = "arrangement-list"
        case arrangementShow = "arrangement-show"
        case arrangementSave = "arrangement-save"
        case arrangementApply = "arrangement-apply"
        case arrangementRemove = "arrangement-remove"
    }

    package init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        switch try container.decode(Command.self, forKey: .command) {
        case .ping: self = .ping
        case .state: self = .state
        case .switch:
            self = .switch(
                workspace: try container.decode(String.self, forKey: .workspace),
                display: try container.decodeIfPresent(String.self, forKey: .display),
                isDryRun: try container.decode(Bool.self, forKey: .isDryRun),
                ifRevision: try container.decodeIfPresent(String.self, forKey: .ifRevision))
        case .moveWorkspace:
            self = .moveWorkspace(
                workspace: try container.decode(String.self, forKey: .workspace),
                display: try container.decode(String.self, forKey: .display),
                isDryRun: try container.decode(Bool.self, forKey: .isDryRun),
                ifRevision: try container.decodeIfPresent(String.self, forKey: .ifRevision))
        case .swap:
            self = .swap(
                workspace: try container.decode(String.self, forKey: .workspace),
                display: try container.decode(String.self, forKey: .display),
                isDryRun: try container.decode(Bool.self, forKey: .isDryRun),
                ifRevision: try container.decodeIfPresent(String.self, forKey: .ifRevision))
        case .send:
            self = .send(
                workspace: try container.decode(String.self, forKey: .workspace),
                window: try container.decodeIfPresent(Int.self, forKey: .window),
                isDryRun: try container.decode(Bool.self, forKey: .isDryRun),
                ifRevision: try container.decodeIfPresent(String.self, forKey: .ifRevision))
        case .zone:
            self = .zone(
                number: try container.decode(Int.self, forKey: .zone),
                window: try container.decodeIfPresent(Int.self, forKey: .window),
                seats: try container.decodeIfPresent(Bool.self, forKey: .seat) ?? false,
                isDryRun: try container.decode(Bool.self, forKey: .isDryRun),
                ifRevision: try container.decodeIfPresent(String.self, forKey: .ifRevision))
        case .focus:
            self = .focus(
                window: try container.decode(Int.self, forKey: .window),
                isDryRun: try container.decode(Bool.self, forKey: .isDryRun),
                ifRevision: try container.decodeIfPresent(String.self, forKey: .ifRevision))
        case .focusDisplay:
            self = .focusDisplay(
                display: try container.decode(String.self, forKey: .display),
                isDryRun: try container.decode(Bool.self, forKey: .isDryRun),
                ifRevision: try container.decodeIfPresent(String.self, forKey: .ifRevision))
        case .rename:
            self = .rename(
                workspace: try container.decode(String.self, forKey: .workspace),
                name: try container.decode(String.self, forKey: .name),
                isDryRun: try container.decode(Bool.self, forKey: .isDryRun),
                ifRevision: try container.decodeIfPresent(String.self, forKey: .ifRevision))
        case .renumber:
            self = .renumber(
                workspace: try container.decode(String.self, forKey: .workspace),
                number: try container.decode(Int.self, forKey: .number),
                isDryRun: try container.decode(Bool.self, forKey: .isDryRun),
                ifRevision: try container.decodeIfPresent(String.self, forKey: .ifRevision))
        case .delete:
            self = .delete(
                workspace: try container.decode(String.self, forKey: .workspace),
                into: try container.decode(String.self, forKey: .into),
                display: try container.decodeIfPresent(String.self, forKey: .display),
                isDryRun: try container.decode(Bool.self, forKey: .isDryRun),
                ifRevision: try container.decodeIfPresent(String.self, forKey: .ifRevision))
        case .showAll:
            self = .showAll(
                off: try container.decodeIfPresent(Bool.self, forKey: .off) ?? false,
                isDryRun: try container.decode(Bool.self, forKey: .isDryRun),
                ifRevision: try container.decodeIfPresent(String.self, forKey: .ifRevision))
        case .new:
            self = .new(
                name: try container.decodeIfPresent(String.self, forKey: .name),
                display: try container.decodeIfPresent(String.self, forKey: .display),
                isDryRun: try container.decode(Bool.self, forKey: .isDryRun),
                ifRevision: try container.decodeIfPresent(String.self, forKey: .ifRevision))
        case .templates: self = .templates
        case .template:
            self = .template(
                name: try container.decode(String.self, forKey: .name),
                workspace: try container.decode(String.self, forKey: .workspace),
                isDryRun: try container.decode(Bool.self, forKey: .isDryRun),
                ifRevision: try container.decodeIfPresent(String.self, forKey: .ifRevision))
        case .variant:
            self = .variant(
                variant: try container.decode(String.self, forKey: .variant),
                workspace: try container.decode(String.self, forKey: .workspace),
                gathers: try container.decodeIfPresent(Bool.self, forKey: .gather) ?? false,
                isDryRun: try container.decode(Bool.self, forKey: .isDryRun),
                ifRevision: try container.decodeIfPresent(String.self, forKey: .ifRevision))
        case .save:
            self = .save(
                name: try container.decode(String.self, forKey: .name),
                overwrite: try container.decode(Bool.self, forKey: .overwrite),
                workspace: try container.decode(String.self, forKey: .workspace),
                isDryRun: try container.decode(Bool.self, forKey: .isDryRun),
                ifRevision: try container.decodeIfPresent(String.self, forKey: .ifRevision))
        case .rules: self = .rules
        case .ruleSet:
            self = .ruleSet(
                app: try container.decode(String.self, forKey: .bundleId),
                workspace: try container.decode(String.self, forKey: .workspace),
                switches: try container.decodeIfPresent(Bool.self, forKey: .switch) ?? false,
                isDryRun: try container.decode(Bool.self, forKey: .isDryRun),
                ifRevision: try container.decodeIfPresent(String.self, forKey: .ifRevision))
        case .ruleRemove:
            self = .ruleRemove(
                app: try container.decode(String.self, forKey: .bundleId),
                isDryRun: try container.decode(Bool.self, forKey: .isDryRun),
                ifRevision: try container.decodeIfPresent(String.self, forKey: .ifRevision))
        case .prefer:
            self = .prefer(
                workspace: try container.decode(String.self, forKey: .workspace),
                slot: try container.decodeIfPresent(String.self, forKey: .slot),
                isDryRun: try container.decode(Bool.self, forKey: .isDryRun),
                ifRevision: try container.decodeIfPresent(String.self, forKey: .ifRevision))
        case .variantAdd:
            self = .variantAdd(
                name: try container.decode(String.self, forKey: .name),
                workspace: try container.decode(String.self, forKey: .workspace),
                isDryRun: try container.decode(Bool.self, forKey: .isDryRun),
                ifRevision: try container.decodeIfPresent(String.self, forKey: .ifRevision))
        case .variantRename:
            self = .variantRename(
                variant: try container.decode(String.self, forKey: .variant),
                name: try container.decode(String.self, forKey: .name),
                workspace: try container.decode(String.self, forKey: .workspace),
                isDryRun: try container.decode(Bool.self, forKey: .isDryRun),
                ifRevision: try container.decodeIfPresent(String.self, forKey: .ifRevision))
        case .variantDelete:
            self = .variantDelete(
                variant: try container.decode(String.self, forKey: .variant),
                workspace: try container.decode(String.self, forKey: .workspace),
                isDryRun: try container.decode(Bool.self, forKey: .isDryRun),
                ifRevision: try container.decodeIfPresent(String.self, forKey: .ifRevision))
        case .seat:
            self = .seat(
                app: try container.decode(String.self, forKey: .bundleId),
                zone: try container.decode(Int.self, forKey: .zone),
                variant: try container.decodeIfPresent(String.self, forKey: .variant),
                workspace: try container.decode(String.self, forKey: .workspace),
                isDryRun: try container.decode(Bool.self, forKey: .isDryRun),
                ifRevision: try container.decodeIfPresent(String.self, forKey: .ifRevision))
        case .unseat:
            self = .unseat(
                app: try container.decode(String.self, forKey: .bundleId),
                variant: try container.decodeIfPresent(String.self, forKey: .variant),
                workspace: try container.decode(String.self, forKey: .workspace),
                isDryRun: try container.decode(Bool.self, forKey: .isDryRun),
                ifRevision: try container.decodeIfPresent(String.self, forKey: .ifRevision))
        case .profileList: self = .profiles
        case .displayRuleList: self = .displayRules(profile: try container.decode(String.self, forKey: .profile))
        case .profileAdd:
            self = try Self.profile(.add(name: container.decode(String.self, forKey: .name)), in: container)
        case .profileRemove:
            self = try Self.profile(.remove(name: container.decode(String.self, forKey: .name)), in: container)
        case .profileUse:
            self = try Self.profile(.use(name: container.decode(String.self, forKey: .name)), in: container)
        case .displayRuleAdd:
            let rule = SlotRule(
                slot: try container.decode(String.self, forKey: .slot),
                nameContains: try container.decodeIfPresent(String.self, forKey: .nameContains),
                uuids: try container.decodeIfPresent(String.self, forKey: .uuid).map { [$0] } ?? [])
            self = try Self.profile(
                .addRule(profile: container.decode(String.self, forKey: .profile), rule: rule), in: container)
        case .displayRuleRemove:
            self = try Self.profile(
                .removeRule(
                    profile: container.decode(String.self, forKey: .profile),
                    slot: container.decode(String.self, forKey: .slot)), in: container)
        case .displayRuleAddUUID:
            self = try Self.profile(
                .addUUID(
                    profile: container.decode(String.self, forKey: .profile),
                    slot: container.decode(String.self, forKey: .slot),
                    uuid: container.decode(String.self, forKey: .uuid)), in: container)
        case .displayRuleRename:
            self = try Self.profile(
                .renameRule(
                    profile: container.decode(String.self, forKey: .profile),
                    slot: container.decode(String.self, forKey: .slot),
                    to: container.decode(String.self, forKey: .newSlot)), in: container)
        case .arrangementList: self = .arrangements
        case .arrangementShow:
            self = .arrangementShow(combination: try container.decodeIfPresent(String.self, forKey: .combination))
        case .arrangementSave: self = try Self.arrangement(.save, in: container)
        case .arrangementApply:
            self = try Self.arrangement(
                .apply(combination: container.decodeIfPresent(String.self, forKey: .combination)), in: container)
        case .arrangementRemove:
            self = try Self.arrangement(
                .remove(combination: container.decodeIfPresent(String.self, forKey: .combination)), in: container)
        }
    }

    /// An `arrangement` request carrying `action` and the line's mutation flags.
    private static func arrangement(_ action: ArrangementAction, in container: KeyedDecodingContainer<CodingKeys>)
        throws -> Self
    {
        .arrangement(
            action, isDryRun: try container.decode(Bool.self, forKey: .isDryRun),
            ifRevision: try container.decodeIfPresent(String.self, forKey: .ifRevision))
    }

    /// A `profile` request carrying `change` and the line's mutation flags.
    private static func profile(_ change: ProfileChange, in container: KeyedDecodingContainer<CodingKeys>) throws
        -> Self
    {
        .profile(
            change, isDryRun: try container.decode(Bool.self, forKey: .isDryRun),
            ifRevision: try container.decodeIfPresent(String.self, forKey: .ifRevision))
    }

    package func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .ping: try container.encode(Command.ping, forKey: .command)
        case .state: try container.encode(Command.state, forKey: .command)
        case .switch(let workspace, let display, let isDryRun, let ifRevision):
            try container.encode(Command.switch, forKey: .command)
            try container.encode(workspace, forKey: .workspace)
            try container.encodeIfPresent(display, forKey: .display)
            try container.encode(isDryRun, forKey: .isDryRun)
            try container.encodeIfPresent(ifRevision, forKey: .ifRevision)
        case .moveWorkspace(let workspace, let display, let isDryRun, let ifRevision):
            try container.encode(Command.moveWorkspace, forKey: .command)
            try container.encode(workspace, forKey: .workspace)
            try container.encode(display, forKey: .display)
            try container.encode(isDryRun, forKey: .isDryRun)
            try container.encodeIfPresent(ifRevision, forKey: .ifRevision)
        case .swap(let workspace, let display, let isDryRun, let ifRevision):
            try container.encode(Command.swap, forKey: .command)
            try container.encode(workspace, forKey: .workspace)
            try container.encode(display, forKey: .display)
            try container.encode(isDryRun, forKey: .isDryRun)
            try container.encodeIfPresent(ifRevision, forKey: .ifRevision)
        case .send(let workspace, let window, let isDryRun, let ifRevision):
            try container.encode(Command.send, forKey: .command)
            try container.encode(workspace, forKey: .workspace)
            try container.encodeIfPresent(window, forKey: .window)
            try container.encode(isDryRun, forKey: .isDryRun)
            try container.encodeIfPresent(ifRevision, forKey: .ifRevision)
        case .zone(let number, let window, let seats, let isDryRun, let ifRevision):
            try container.encode(Command.zone, forKey: .command)
            try container.encode(number, forKey: .zone)
            try container.encodeIfPresent(window, forKey: .window)
            // Only when set, so a line without `--seat` stays as it was.
            if seats { try container.encode(true, forKey: .seat) }
            try container.encode(isDryRun, forKey: .isDryRun)
            try container.encodeIfPresent(ifRevision, forKey: .ifRevision)
        case .focus(let window, let isDryRun, let ifRevision):
            try container.encode(Command.focus, forKey: .command)
            try container.encode(window, forKey: .window)
            try container.encode(isDryRun, forKey: .isDryRun)
            try container.encodeIfPresent(ifRevision, forKey: .ifRevision)
        case .focusDisplay(let display, let isDryRun, let ifRevision):
            try container.encode(Command.focusDisplay, forKey: .command)
            try container.encode(display, forKey: .display)
            try container.encode(isDryRun, forKey: .isDryRun)
            try container.encodeIfPresent(ifRevision, forKey: .ifRevision)
        case .rename(let workspace, let name, let isDryRun, let ifRevision):
            try container.encode(Command.rename, forKey: .command)
            try container.encode(workspace, forKey: .workspace)
            try container.encode(name, forKey: .name)
            try container.encode(isDryRun, forKey: .isDryRun)
            try container.encodeIfPresent(ifRevision, forKey: .ifRevision)
        case .renumber(let workspace, let number, let isDryRun, let ifRevision):
            try container.encode(Command.renumber, forKey: .command)
            try container.encode(workspace, forKey: .workspace)
            try container.encode(number, forKey: .number)
            try container.encode(isDryRun, forKey: .isDryRun)
            try container.encodeIfPresent(ifRevision, forKey: .ifRevision)
        case .delete(let workspace, let into, let display, let isDryRun, let ifRevision):
            try container.encode(Command.delete, forKey: .command)
            try container.encode(workspace, forKey: .workspace)
            try container.encode(into, forKey: .into)
            try container.encodeIfPresent(display, forKey: .display)
            try container.encode(isDryRun, forKey: .isDryRun)
            try container.encodeIfPresent(ifRevision, forKey: .ifRevision)
        case .showAll(let off, let isDryRun, let ifRevision):
            try container.encode(Command.showAll, forKey: .command)
            if off { try container.encode(true, forKey: .off) }
            try container.encode(isDryRun, forKey: .isDryRun)
            try container.encodeIfPresent(ifRevision, forKey: .ifRevision)
        case .new(let name, let display, let isDryRun, let ifRevision):
            try container.encode(Command.new, forKey: .command)
            try container.encodeIfPresent(name, forKey: .name)
            try container.encodeIfPresent(display, forKey: .display)
            try container.encode(isDryRun, forKey: .isDryRun)
            try container.encodeIfPresent(ifRevision, forKey: .ifRevision)
        case .templates: try container.encode(Command.templates, forKey: .command)
        case .template(let name, let workspace, let isDryRun, let ifRevision):
            try container.encode(Command.template, forKey: .command)
            try container.encode(name, forKey: .name)
            try container.encode(workspace, forKey: .workspace)
            try container.encode(isDryRun, forKey: .isDryRun)
            try container.encodeIfPresent(ifRevision, forKey: .ifRevision)
        case .variant(let variant, let workspace, let gathers, let isDryRun, let ifRevision):
            try container.encode(Command.variant, forKey: .command)
            try container.encode(variant, forKey: .variant)
            try container.encode(workspace, forKey: .workspace)
            // Only when set, so a line without `--gather` stays as it was.
            if gathers { try container.encode(true, forKey: .gather) }
            try container.encode(isDryRun, forKey: .isDryRun)
            try container.encodeIfPresent(ifRevision, forKey: .ifRevision)
        case .save(let name, let overwrite, let workspace, let isDryRun, let ifRevision):
            try container.encode(Command.save, forKey: .command)
            try container.encode(name, forKey: .name)
            try container.encode(overwrite, forKey: .overwrite)
            try container.encode(workspace, forKey: .workspace)
            try container.encode(isDryRun, forKey: .isDryRun)
            try container.encodeIfPresent(ifRevision, forKey: .ifRevision)
        case .rules: try container.encode(Command.rules, forKey: .command)
        case .ruleSet(let app, let workspace, let switches, let isDryRun, let ifRevision):
            try container.encode(Command.ruleSet, forKey: .command)
            try container.encode(app, forKey: .bundleId)
            try container.encode(workspace, forKey: .workspace)
            // Only when set, so a line without `--switch` stays as it was.
            if switches { try container.encode(true, forKey: .switch) }
            try container.encode(isDryRun, forKey: .isDryRun)
            try container.encodeIfPresent(ifRevision, forKey: .ifRevision)
        case .ruleRemove(let app, let isDryRun, let ifRevision):
            try container.encode(Command.ruleRemove, forKey: .command)
            try container.encode(app, forKey: .bundleId)
            try container.encode(isDryRun, forKey: .isDryRun)
            try container.encodeIfPresent(ifRevision, forKey: .ifRevision)
        case .prefer(let workspace, let slot, let isDryRun, let ifRevision):
            try container.encode(Command.prefer, forKey: .command)
            try container.encode(workspace, forKey: .workspace)
            try container.encodeIfPresent(slot, forKey: .slot)
            try container.encode(isDryRun, forKey: .isDryRun)
            try container.encodeIfPresent(ifRevision, forKey: .ifRevision)
        case .variantAdd(let name, let workspace, let isDryRun, let ifRevision):
            try container.encode(Command.variantAdd, forKey: .command)
            try container.encode(name, forKey: .name)
            try container.encode(workspace, forKey: .workspace)
            try container.encode(isDryRun, forKey: .isDryRun)
            try container.encodeIfPresent(ifRevision, forKey: .ifRevision)
        case .variantRename(let variant, let name, let workspace, let isDryRun, let ifRevision):
            try container.encode(Command.variantRename, forKey: .command)
            try container.encode(variant, forKey: .variant)
            try container.encode(name, forKey: .name)
            try container.encode(workspace, forKey: .workspace)
            try container.encode(isDryRun, forKey: .isDryRun)
            try container.encodeIfPresent(ifRevision, forKey: .ifRevision)
        case .variantDelete(let variant, let workspace, let isDryRun, let ifRevision):
            try container.encode(Command.variantDelete, forKey: .command)
            try container.encode(variant, forKey: .variant)
            try container.encode(workspace, forKey: .workspace)
            try container.encode(isDryRun, forKey: .isDryRun)
            try container.encodeIfPresent(ifRevision, forKey: .ifRevision)
        case .seat(let app, let zone, let variant, let workspace, let isDryRun, let ifRevision):
            try container.encode(Command.seat, forKey: .command)
            try container.encode(app, forKey: .bundleId)
            try container.encode(zone, forKey: .zone)
            try container.encodeIfPresent(variant, forKey: .variant)
            try container.encode(workspace, forKey: .workspace)
            try container.encode(isDryRun, forKey: .isDryRun)
            try container.encodeIfPresent(ifRevision, forKey: .ifRevision)
        case .unseat(let app, let variant, let workspace, let isDryRun, let ifRevision):
            try container.encode(Command.unseat, forKey: .command)
            try container.encode(app, forKey: .bundleId)
            try container.encodeIfPresent(variant, forKey: .variant)
            try container.encode(workspace, forKey: .workspace)
            try container.encode(isDryRun, forKey: .isDryRun)
            try container.encodeIfPresent(ifRevision, forKey: .ifRevision)
        case .profiles: try container.encode(Command.profileList, forKey: .command)
        case .displayRules(let profile):
            try container.encode(Command.displayRuleList, forKey: .command)
            try container.encode(profile, forKey: .profile)
        case .profile(let change, let isDryRun, let ifRevision):
            switch change {
            case .add(let name):
                try container.encode(Command.profileAdd, forKey: .command)
                try container.encode(name, forKey: .name)
            case .remove(let name):
                try container.encode(Command.profileRemove, forKey: .command)
                try container.encode(name, forKey: .name)
            case .use(let name):
                try container.encode(Command.profileUse, forKey: .command)
                try container.encode(name, forKey: .name)
            case .addRule(let profile, let rule):
                try container.encode(Command.displayRuleAdd, forKey: .command)
                try container.encode(profile, forKey: .profile)
                try container.encode(rule.slot, forKey: .slot)
                try container.encodeIfPresent(rule.nameContains, forKey: .nameContains)
                try container.encodeIfPresent(rule.uuids.first, forKey: .uuid)
            case .removeRule(let profile, let slot):
                try container.encode(Command.displayRuleRemove, forKey: .command)
                try container.encode(profile, forKey: .profile)
                try container.encode(slot, forKey: .slot)
            case .addUUID(let profile, let slot, let uuid):
                try container.encode(Command.displayRuleAddUUID, forKey: .command)
                try container.encode(profile, forKey: .profile)
                try container.encode(slot, forKey: .slot)
                try container.encode(uuid, forKey: .uuid)
            case .renameRule(let profile, let slot, let new):
                try container.encode(Command.displayRuleRename, forKey: .command)
                try container.encode(profile, forKey: .profile)
                try container.encode(slot, forKey: .slot)
                try container.encode(new, forKey: .newSlot)
            }
            try container.encode(isDryRun, forKey: .isDryRun)
            try container.encodeIfPresent(ifRevision, forKey: .ifRevision)
        case .arrangements: try container.encode(Command.arrangementList, forKey: .command)
        case .arrangementShow(let combination):
            try container.encode(Command.arrangementShow, forKey: .command)
            try container.encodeIfPresent(combination, forKey: .combination)
        case .arrangement(let action, let isDryRun, let ifRevision):
            switch action {
            case .save:
                try container.encode(Command.arrangementSave, forKey: .command)
            case .apply(let combination):
                try container.encode(Command.arrangementApply, forKey: .command)
                try container.encodeIfPresent(combination, forKey: .combination)
            case .remove(let combination):
                try container.encode(Command.arrangementRemove, forKey: .command)
                try container.encodeIfPresent(combination, forKey: .combination)
            }
            try container.encode(isDryRun, forKey: .isDryRun)
            try container.encodeIfPresent(ifRevision, forKey: .ifRevision)
        }
        try container.encode(CommandProtocol.version, forKey: .protocolVersion)
    }
}
