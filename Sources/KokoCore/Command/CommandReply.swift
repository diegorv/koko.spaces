import Foundation

/// The running app's one-line answer to a request. The client decodes it
/// and prints it again, so it is `Codable` both ways. A success and an
/// error share only `app`, `ok` and `protocol`, and `revision` when the
/// Engine answered: neither writes the other's keys. Only a mutation's
/// reply writes `null`, for `display` and `workspace`, so every mutation
/// reply has the same keys; `acted` and `ended` are always there, `acted`'s
/// own keys only when they apply.
package struct CommandReply: Equatable, Sendable {
    /// The app's version and build, as `AppVersion.wireText` gives them.
    package let app: String
    /// The protocol the reply is written in.
    package let protocolVersion: Int
    package let outcome: Outcome

    package enum Outcome: Equatable, Sendable {
        /// `koko ping`'s answer.
        case ping(Ping)
        /// `koko state`'s answer: the text `ReadModel.encoded()` gave, which
        /// the client prints as it is, so it is byte for byte what the file
        /// path prints.
        case state(String)
        /// `koko templates`' answer: the built-in templates in
        /// `BuiltInTemplates.all` order, then the owner's in the order they
        /// were saved. The client prints only this array.
        case templates([TemplateEntry])
        /// `koko rules`' answer: the app rules and preferred displays of the
        /// settings, and each connected display's slot. The client prints
        /// only this object.
        case rules(RulesListing)
        /// `koko profile list` and `koko display-rule list`'s answer. The
        /// client prints only this object.
        case profiles(ProfilesListing)
        /// `koko arrangement list`'s answer. The client prints only this object.
        case arrangements(ArrangementsListing)
        /// `koko arrangement show`'s answer. The client prints only this object.
        case arrangement(SavedArrangementDetail)
        /// What a command that may change the desk did, or would do for a dry run.
        case mutation(Mutation)
        /// A refused or failed request: `ok` is false. `revision` is the
        /// Engine's when it refused the request, nil for a reply made without it.
        /// `conflict` comes with a `revision_conflict` only.
        case failure(Failure, revision: String? = nil, conflict: Conflict? = nil)
    }

    package struct Ping: Equatable, Sendable {
        /// The app's process id.
        package let pid: Int32
        /// `state.isLaunched`: the first `launched` event gave koko its workspaces.
        package let isReady: Bool
        package let trust: AccessibilityTrust
        /// The Engine's revision token, read with `isReady` between two loop steps.
        package let revision: String

        package init(pid: Int32, isReady: Bool, trust: AccessibilityTrust, revision: String) {
            self.pid = pid
            self.isReady = isReady
            self.trust = trust
            self.revision = revision
        }
    }

    /// The success reply of `switch` and every later command that may change the desk.
    package struct Mutation: Equatable, Sendable {
        /// Whether the revision moved, the settings were written or a mode
        /// ended; for a dry run, whether it would.
        package let changed: Bool
        /// The revision once the command was handled.
        package let revision: String
        package let isDryRun: Bool
        /// True when the command only moved the focus (`focus`,
        /// `focus-display`) and nothing else changed.
        package let isFocusOnly: Bool
        /// The key of the display the command acted on; nil for a command with none.
        package let display: String?
        /// The command layer's lines, then the core's announce texts.
        package let messages: [String]
        /// The workspace a command created; nil for every other command.
        package let workspace: Workspace?
        /// What the command acted on, or for a dry run would act on.
        package let acted: Acted
        /// The modes and prompts the command ended, or for a dry run would
        /// end, in this order: `showAll`, `buildMode`, `namePrompt`,
        /// `templatePrompt`, `variantPrompt`; empty when none.
        package let ended: [String]

        package init(
            changed: Bool, revision: String, isDryRun: Bool, isFocusOnly: Bool, display: String?, messages: [String],
            workspace: Workspace?, acted: Acted, ended: [String] = []
        ) {
            self.changed = changed
            self.revision = revision
            self.isDryRun = isDryRun
            self.isFocusOnly = isFocusOnly
            self.display = display
            self.messages = messages
            self.workspace = workspace
            self.acted = acted
            self.ended = ended
        }
    }

    /// The reply's `workspace` object: `{"id", "name", "number"}`, `number`
    /// written as `null` for a workspace with none.
    package struct Workspace: Equatable, Sendable, Codable {
        package let id: Int
        package let number: Int?
        package let name: String

        private enum CodingKeys: String, CodingKey {
            case id, number, name
        }

        package init(id: Int, number: Int?, name: String) {
            self.id = id
            self.number = number
            self.name = name
        }

        package init(_ workspace: KokoCore.Workspace) {
            self.init(id: workspace.id.rawValue, number: workspace.number, name: workspace.name)
        }

        package func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(id, forKey: .id)
            try container.encode(number, forKey: .number)
            try container.encode(name, forKey: .name)
        }
    }

    /// The reply's `acted` object: the workspace, window and variant the
    /// command acted on, each key present only when the command has one,
    /// `{}` when it has none.
    package struct Acted: Equatable, Sendable, Codable {
        package var workspace: Workspace?
        package var window: Window?
        package var variant: Variant?

        package init(workspace: Workspace? = nil, window: Window? = nil, variant: Variant? = nil) {
            self.workspace = workspace
            self.window = window
            self.variant = variant
        }
    }

    /// `acted.window`: `{"app", "key"}`, the window key and its app's bundle id.
    package struct Window: Equatable, Sendable, Codable {
        package let key: Int
        package let app: String

        package init(key: Int, app: String) {
            self.key = key
            self.app = app
        }
    }

    /// `acted.variant`: `{"name", "number"}`, its 1-based number.
    package struct Variant: Equatable, Sendable, Codable {
        package let number: Int
        package let name: String

        package init(number: Int, name: String) {
            self.number = number
            self.name = name
        }
    }

    /// One template of `koko templates`: `{"builtIn", "name", "zones"}`.
    package struct TemplateEntry: Equatable, Sendable, Codable {
        package let isBuiltIn: Bool
        package let name: String
        /// In layout order, numbered from 1.
        package let zones: [TemplateZone]

        private enum CodingKeys: String, CodingKey {
            case name, zones
            case isBuiltIn = "builtIn"
        }

        package init(_ template: Template, isBuiltIn: Bool) {
            self.isBuiltIn = isBuiltIn
            name = template.name
            zones = template.zones.enumerated().map { index, rect in
                TemplateZone(
                    number: index + 1, x: rect.x, y: rect.y, width: rect.w, height: rect.h,
                    accordion: template.accordions.first { $0.zone == index + 1 }?.direction)
            }
        }
    }

    /// A template's zone: the shape of a variant zone in `koko state`
    /// without `apps`, `{"accordion", "height", "number", "width", "x", "y"}`,
    /// `accordion` written as `null` for an ordinary zone.
    package struct TemplateZone: Equatable, Sendable, Codable {
        package let number: Int
        package let x: Double
        package let y: Double
        package let width: Double
        package let height: Double
        package let accordion: AccordionDirection?

        private enum CodingKeys: String, CodingKey {
            case number, x, y, width, height, accordion
        }

        package init(number: Int, x: Double, y: Double, width: Double, height: Double, accordion: AccordionDirection?) {
            self.number = number
            self.x = x
            self.y = y
            self.width = width
            self.height = height
            self.accordion = accordion
        }

        package func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(number, forKey: .number)
            try container.encode(x, forKey: .x)
            try container.encode(y, forKey: .y)
            try container.encode(width, forKey: .width)
            try container.encode(height, forKey: .height)
            try container.encode(accordion, forKey: .accordion)
        }
    }

    /// The `rules` object of `koko rules`: `{"appRules", "displays", "preferredDisplays"}`.
    package struct RulesListing: Equatable, Sendable, Codable {
        /// In settings order, where a new rule goes last; each `{"app", "workspace"}`.
        package let appRules: [AppRule]
        /// The active profile's, by workspace number; none with no active profile.
        package let preferredDisplays: [PreferredDisplay]
        /// Every connected display, in `koko state`'s order.
        package let displays: [DisplaySlot]

        package init(appRules: [AppRule], preferredDisplays: [Int: String], displays: [DisplaySlot] = []) {
            self.appRules = appRules
            self.preferredDisplays = preferredDisplays.sorted { $0.key < $1.key }.map {
                PreferredDisplay(slot: $0.value, workspace: $0.key)
            }
            self.displays = displays
        }
    }

    /// A connected display's slot, `{"display", "slot", "uuid"}`: `slot` is
    /// `unclassified` for a display no rule of the active profile matches,
    /// and `uuid` the CoreGraphics UUID a `--uuid` rule names.
    package struct DisplaySlot: Equatable, Sendable, Codable {
        package let display: String
        package let slot: String
        package let uuid: String

        package init(display: String, slot: String, uuid: String) {
            self.display = display
            self.slot = slot
            self.uuid = uuid
        }

        /// Each display of `state`, in reading order, with its slot.
        package static func all(in state: WorkspaceState) -> [DisplaySlot] {
            let slots = state.slots
            return state.displaysInReadingOrder.map {
                DisplaySlot(display: $0.id.key, slot: slots[$0.id] ?? SlotRule.unclassified, uuid: $0.id.uuid)
            }
        }
    }

    /// The display profiles of the settings, `{"active", "profiles"}`:
    /// `active` the active profile's name, `null` for none.
    package struct ProfilesListing: Equatable, Sendable, Codable {
        package let active: String?
        /// In the order they were added, each with its rules in order.
        package let profiles: [DisplayProfile]

        package init(active: String?, profiles: [DisplayProfile]) {
            self.active = active
            self.profiles = profiles
        }

        private enum CodingKeys: String, CodingKey {
            case active, profiles
        }

        package func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(active, forKey: .active)
            try container.encode(profiles, forKey: .profiles)
        }
    }

    /// The saved arrangements, `{"active", "arrangements", "combination"}`:
    /// `active` the active profile's name, `null` for none, `combination`
    /// the connected one (`WorkspaceState.combination`).
    package struct ArrangementsListing: Equatable, Sendable, Codable {
        package let active: String?
        package let combination: String
        /// By profile name, then combination.
        package let arrangements: [SavedArrangementEntry]

        package init(active: String?, combination: String, arrangements: [SavedArrangementEntry]) {
            self.active = active
            self.combination = combination
            self.arrangements = arrangements
        }

        /// The saved arrangements of `state`.
        package init(state: WorkspaceState) {
            self.init(
                active: state.activeProfile, combination: state.combination,
                arrangements: state.savedArrangements.sorted { $0.key < $1.key }.flatMap { profile, saved in
                    saved.sorted { $0.key < $1.key }.map { combination, arrangement in
                        SavedArrangementEntry(
                            profile: profile, combination: combination,
                            shown: arrangement.shown.mapValues(\.rawValue),
                            workspaces: arrangement.workspaces.map(\.id.rawValue), savedAt: arrangement.savedAt)
                    }
                })
        }

        private enum CodingKeys: String, CodingKey {
            case active, combination, arrangements
        }

        package func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(active, forKey: .active)
            try container.encode(combination, forKey: .combination)
            try container.encode(arrangements, forKey: .arrangements)
        }
    }

    /// One saved arrangement, `{"combination", "profile", "savedAt",
    /// "shown", "workspaces"}`: `shown` the id of the workspace each slot
    /// showed, `workspaces` the ids of the workspaces whose layouts it
    /// holds, `savedAt` the time of the save as `koko log` prints it
    /// (`2026-11-28T23:20:05Z`), `null` for a save from before saves were stamped.
    package struct SavedArrangementEntry: Equatable, Sendable, Codable {
        package let profile: String
        package let combination: String
        package let shown: [String: Int]
        package let workspaces: [Int]
        package let savedAt: Date?

        package init(
            profile: String, combination: String, shown: [String: Int], workspaces: [Int], savedAt: Date? = nil
        ) {
            self.profile = profile
            self.combination = combination
            self.shown = shown
            self.workspaces = workspaces
            self.savedAt = savedAt
        }

        private enum CodingKeys: String, CodingKey {
            case profile, combination, shown, workspaces, savedAt
        }

        package init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            profile = try container.decode(String.self, forKey: .profile)
            combination = try container.decode(String.self, forKey: .combination)
            shown = try container.decode([String: Int].self, forKey: .shown)
            workspaces = try container.decode([Int].self, forKey: .workspaces)
            savedAt = try container.decodeIfPresent(String.self, forKey: .savedAt).map {
                try Date($0, strategy: .iso8601)
            }
        }

        package func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(profile, forKey: .profile)
            try container.encode(combination, forKey: .combination)
            try container.encode(shown, forKey: .shown)
            try container.encode(workspaces, forKey: .workspaces)
            try container.encode(savedAt?.formatted(.iso8601), forKey: .savedAt)
        }
    }

    /// A workspace number's preferred display, `{"slot", "workspace"}`,
    /// `slot` a slot of the active profile, connected or not.
    package struct PreferredDisplay: Equatable, Sendable, Codable {
        package let slot: String
        package let workspace: Int

        package init(slot: String, workspace: Int) {
            self.slot = slot
            self.workspace = workspace
        }
    }

    /// The `error` object: `{"choices":[…],"code":"…","message":"…"}`.
    package struct Failure: Error, Equatable, Sendable, Codable {
        package let code: CommandErrorCode
        /// One line for a person; the client prints it as `koko: <message>`.
        package let message: String
        /// The valid values when the request named one that does not exist.
        package let choices: [String]

        package init(code: CommandErrorCode, message: String, choices: [String]) {
            self.code = code
            self.message = message
            self.choices = choices
        }
    }

    /// The `conflict` object of a `revision_conflict`: `{"changed":[…]}`.
    package struct Conflict: Equatable, Sendable, Codable {
        /// What differs between the desk the if-revision saw and the desk
        /// now (`ReadModel.changedParts(since:)`); nil, encoded as `null`,
        /// when koko cannot tell: the token is from another run, malformed,
        /// or older than the revisions koko keeps.
        package let changed: [String]?

        package init(changed: [String]?) {
            self.changed = changed
        }

        private enum CodingKeys: String, CodingKey {
            case changed
        }

        package func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(changed, forKey: .changed)
        }
    }

    package init(app: String, protocolVersion: Int = CommandProtocol.version, outcome: Outcome) {
        self.app = app
        self.protocolVersion = protocolVersion
        self.outcome = outcome
    }

    package static func ping(
        app: String, pid: Int32, isReady: Bool, trust: AccessibilityTrust, revision: String
    ) -> CommandReply {
        CommandReply(app: app, outcome: .ping(Ping(pid: pid, isReady: isReady, trust: trust, revision: revision)))
    }

    /// The error reply of a request the Engine no longer answers.
    package static func shuttingDown(app: String) -> CommandReply {
        CommandReply(
            app: app, outcome: .failure(Failure(code: .shuttingDown, message: "koko is shutting down", choices: [])))
    }

    /// The server's answer to a request in `requestProtocol`.
    package static func protocolMismatch(app: String, requestProtocol: Int) -> CommandReply {
        let message =
            "koko speaks protocol \(CommandProtocol.version), and this request used protocol \(requestProtocol)"
        let failure = Failure(code: .protocolMismatch, message: message, choices: [])
        return CommandReply(app: app, outcome: .failure(failure))
    }

    /// The reply as one line, without its newline.
    package func line() throws -> Data { try CommandProtocol.encode(self) }

    package static func decode(line: Data) throws -> CommandReply {
        try JSONDecoder().decode(CommandReply.self, from: line)
    }
}

extension CommandReply: Codable {
    private enum CodingKeys: String, CodingKey {
        case acted, app, arrangement, arrangements, changed, conflict, display, ended, error, messages, ok, pid,
            profiles, ready,
            revision, rules, state, templates, trust, workspace
        case isDryRun = "dryRun"
        case isFocusOnly = "focusOnly"
        case protocolVersion = "protocol"
    }

    private enum Trust: String, Codable {
        case trusted, untrusted, revoked

        init(_ trust: AccessibilityTrust) {
            switch trust {
            case .trusted: self = .trusted
            case .untrusted: self = .untrusted
            case .revoked: self = .revoked
            }
        }

        var reading: AccessibilityTrust {
            switch self {
            case .trusted: .trusted
            case .untrusted: .untrusted
            case .revoked: .revoked
            }
        }
    }

    /// The `error` object with its code as text, so a code this client
    /// does not know still decodes.
    private struct WireFailure: Decodable {
        let code: String
        let message: String
        let choices: [String]
    }

    /// Decodes `protocol` first: a reply in another protocol becomes a
    /// `protocol_mismatch` failure whatever else it holds, since its shape
    /// may be one this client does not know. So does an error code this
    /// client does not know: the app and the client ship in one bundle.
    package init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let version = try container.decode(Int.self, forKey: .protocolVersion)
        guard version == CommandProtocol.version else {
            let message =
                "koko answered in protocol \(version), and this client speaks protocol \(CommandProtocol.version)"
            self.init(
                app: (try? container.decode(String.self, forKey: .app)) ?? "", protocolVersion: version,
                outcome: .failure(Failure(code: .protocolMismatch, message: message, choices: [])))
            return
        }
        let app = try container.decode(String.self, forKey: .app)
        let outcome: Outcome
        if try container.decode(Bool.self, forKey: .ok) {
            if let state = try container.decodeIfPresent(String.self, forKey: .state) {
                outcome = .state(state)
            } else if let changed = try container.decodeIfPresent(Bool.self, forKey: .changed) {
                outcome = .mutation(
                    Mutation(
                        changed: changed, revision: try container.decode(String.self, forKey: .revision),
                        isDryRun: try container.decode(Bool.self, forKey: .isDryRun),
                        isFocusOnly: try container.decode(Bool.self, forKey: .isFocusOnly),
                        display: try container.decodeIfPresent(String.self, forKey: .display),
                        messages: try container.decode([String].self, forKey: .messages),
                        workspace: try container.decodeIfPresent(Workspace.self, forKey: .workspace),
                        acted: try container.decode(Acted.self, forKey: .acted),
                        ended: try container.decode([String].self, forKey: .ended)))
            } else if let templates = try container.decodeIfPresent([TemplateEntry].self, forKey: .templates) {
                outcome = .templates(templates)
            } else if let rules = try container.decodeIfPresent(RulesListing.self, forKey: .rules) {
                outcome = .rules(rules)
            } else if let profiles = try container.decodeIfPresent(ProfilesListing.self, forKey: .profiles) {
                outcome = .profiles(profiles)
            } else if let arrangements = try container.decodeIfPresent(
                ArrangementsListing.self, forKey: .arrangements)
            {
                outcome = .arrangements(arrangements)
            } else if let arrangement = try container.decodeIfPresent(
                SavedArrangementDetail.self, forKey: .arrangement)
            {
                outcome = .arrangement(arrangement)
            } else {
                outcome = .ping(
                    Ping(
                        pid: try container.decode(Int32.self, forKey: .pid),
                        isReady: try container.decode(Bool.self, forKey: .ready),
                        trust: try container.decode(Trust.self, forKey: .trust).reading,
                        revision: try container.decode(String.self, forKey: .revision)))
            }
        } else {
            let wire = try container.decode(WireFailure.self, forKey: .error)
            let failure =
                if let code = CommandErrorCode(rawValue: wire.code) {
                    Failure(code: code, message: wire.message, choices: wire.choices)
                } else {
                    Failure(
                        code: .protocolMismatch,
                        message: "koko answered with the error code \(wire.code), which this client does not know",
                        choices: [])
                }
            outcome = .failure(
                failure, revision: try container.decodeIfPresent(String.self, forKey: .revision),
                conflict: try container.decodeIfPresent(Conflict.self, forKey: .conflict))
        }
        self.init(app: app, protocolVersion: version, outcome: outcome)
    }

    package func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(app, forKey: .app)
        try container.encode(protocolVersion, forKey: .protocolVersion)
        switch outcome {
        case .ping(let ping):
            try container.encode(true, forKey: .ok)
            try container.encode(ping.pid, forKey: .pid)
            try container.encode(ping.isReady, forKey: .ready)
            try container.encode(Trust(ping.trust), forKey: .trust)
            try container.encode(ping.revision, forKey: .revision)
        case .state(let state):
            try container.encode(true, forKey: .ok)
            try container.encode(state, forKey: .state)
        case .templates(let templates):
            try container.encode(true, forKey: .ok)
            try container.encode(templates, forKey: .templates)
        case .rules(let rules):
            try container.encode(true, forKey: .ok)
            try container.encode(rules, forKey: .rules)
        case .profiles(let profiles):
            try container.encode(true, forKey: .ok)
            try container.encode(profiles, forKey: .profiles)
        case .arrangements(let arrangements):
            try container.encode(true, forKey: .ok)
            try container.encode(arrangements, forKey: .arrangements)
        case .arrangement(let arrangement):
            try container.encode(true, forKey: .ok)
            try container.encode(arrangement, forKey: .arrangement)
        case .mutation(let mutation):
            try container.encode(true, forKey: .ok)
            try container.encode(mutation.changed, forKey: .changed)
            try container.encode(mutation.revision, forKey: .revision)
            try container.encode(mutation.isDryRun, forKey: .isDryRun)
            try container.encode(mutation.isFocusOnly, forKey: .isFocusOnly)
            try container.encode(mutation.display, forKey: .display)
            try container.encode(mutation.messages, forKey: .messages)
            try container.encode(mutation.workspace, forKey: .workspace)
            try container.encode(mutation.acted, forKey: .acted)
            try container.encode(mutation.ended, forKey: .ended)
        case .failure(let failure, let revision, let conflict):
            try container.encode(false, forKey: .ok)
            try container.encode(failure, forKey: .error)
            try container.encodeIfPresent(revision, forKey: .revision)
            try container.encodeIfPresent(conflict, forKey: .conflict)
        }
    }
}
