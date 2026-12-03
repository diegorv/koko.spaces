import Foundation
import KokoCore

@MainActor
final class VariantMirrorPersistence {
    struct Launch: Sendable {
        let state: WorkspaceState?
        let edits: [Int: [VariantDefinition]]
    }

    let files: LiveSettingsFile?
    let initialSettings: UserSettings
    var confirmed: VariantMirror
    var confirmedReceipt: UUID?
    var durable: VariantMirror?
    var intentID: UUID?
    var needsRetry = false
    var uncertain = false
    var blocked = false
    var prepared = false
    var preparation: Task<Launch, Never>?
    var retry: (any ScheduledCall)?
    var retryForID: UUID?
    /// The files whose skipped write has been written to the log since
    /// their last write that succeeded.
    var skipsLogged: Set<MirroredFile> = []

    /// The two files the mirror guards.
    enum MirroredFile: String {
        case runtimeState = "state.json"
        case settings = "settings.json"
    }

    init(settings: UserSettings, files: LiveSettingsFile?) {
        initialSettings = settings
        confirmed = VariantMirror(definitions: settings.variants)
        confirmedReceipt = settings.variantMirrorReceipt
        self.files = files
    }
}

extension Engine {
    /// `action` is the HUD sentence; its final period is dropped so the line
    /// reads `<action>: <Type> <code>` like the other `logError` lines.
    func reportMirrorProblem(_ action: String, _ error: any Error) {
        let action = action.hasSuffix(".") ? String(action.dropLast()) : action
        eventLog.with(.variantRecovery).logError(action, error)
    }

    /// Writes, at error, that a write of `file` was skipped because the
    /// mirror is blocked or could not be settled: once, until a write of
    /// that file succeeds (`writeSucceeded(_:)`), since every later write of
    /// a blocked run is skipped too.
    func logSkippedWrite(of file: VariantMirrorPersistence.MirroredFile) {
        guard mirrors.skipsLogged.insert(file).inserted else { return }
        let category: EventLogRecord.Category = file == .runtimeState ? .runtimeState : .settings
        let reason = mirrors.blocked ? "blocked" : "unsettled"
        eventLog.with(category).log(level: .error, "\(file.rawValue) write skipped: variant mirror \(reason)")
    }

    func writeSucceeded(_ file: VariantMirrorPersistence.MirroredFile) {
        mirrors.skipsLogged.remove(file)
    }

    /// The first settings write or trusted launch prepares reconciliation once. A failure to protect the
    /// original pair leaves the Engine unlaunched and the writers closed, including during quit.
    func prepareVariantLaunch() async -> VariantMirrorPersistence.Launch {
        if let preparation = mirrors.preparation { return await preparation.value }
        let preparation = Task {
            defer { mirrors.prepared = true }
            let disk = mirrors.initialSettings
            guard let (state, intent) = await readRuntimeState() else {
                return VariantMirrorPersistence.Launch(state: nil, edits: disk.variants)
            }
            let desired = VariantMirror(state)
            let receiptMatches = intent != nil && disk.variantMirrorReceipt == intent?.id
            let base = receiptMatches ? desired : intent?.base
            let reconciliation = desired.reconcile(base: base, settings: disk.variants)
            if reconciliation.archive, let files = mirrors.files {
                do {
                    let url = try await files.archiveVariantFiles()
                    let conflicts = reconciliation.ambiguousNumbers.map(String.init).joined(separator: ", ")
                    let detail =
                        conflicts.isEmpty ? "" : " Reapply independent edits for workspace numbers \(conflicts)."
                    hud.announce("Variant recovery copies: \(url.path).\(detail)")
                    // The path is private and the workspace numbers are public
                    // ids, so the numbers get a line of their own.
                    let recoveryLog = eventLog.with(.variantRecovery)
                    recoveryLog.log("Variant recovery copies:", private: "\(url.path).", separator: " ")
                    if !conflicts.isEmpty {
                        recoveryLog.log("Reapply independent edits for workspace numbers \(conflicts).")
                    }
                } catch {
                    mirrors.blocked = true
                    let action =
                        "Could not archive state.json and settings.json. Check the application support folder and relaunch."
                    hud.announce(action)
                    reportMirrorProblem(action, error)
                }
            }
            mirrors.confirmed = VariantMirror(owners: base?.owners ?? desired.owners, definitions: disk.variants)
            mirrors.durable = desired
            mirrors.intentID = intent?.id
            return VariantMirrorPersistence.Launch(state: state, edits: reconciliation.edits)
        }
        mirrors.preparation = preparation
        return await preparation.value
    }

    /// Keep the receipt with the definitions it confirms, including when a queued preference save
    /// needs to recreate the whole file after this write finishes.
    func confirmVariantMirror(_ projection: VariantMirror, receipt: UUID?) {
        mirrors.confirmed = projection
        mirrors.confirmedReceipt = receipt
        if settings.variants == projection.definitions { settings.variantMirrorReceipt = receipt }
    }

    /// A writer can report failure after an atomic replacement. Inspect its outcome before a later
    /// runtime or settings write supersedes the evidence for that write.
    func settleUncertainMirror() async -> Bool {
        guard mirrors.uncertain else { return true }
        guard let files = mirrors.files, let desired = mirrors.durable else { return false }
        do {
            let disk = try await files.readVariantMirror()
            if disk.definitions == desired.definitions {
                confirmVariantMirror(desired, receipt: disk.receipt)
                if VariantMirror(state) == desired { mirrors.needsRetry = false }
            } else if disk.definitions == mirrors.confirmed.definitions {
                confirmVariantMirror(mirrors.confirmed, receipt: disk.receipt)
            } else {
                hud.announce("Variant settings changed during recovery. Relaunch to reconcile the two files.")
                return false
            }
            mirrors.uncertain = false
            return true
        } catch {
            reportMirrorProblem("Cannot verify the variant mirror. Check settings.json and relaunch.", error)
            return false
        }
    }

    func scheduleMirrorRetry() {
        guard let id = mirrors.intentID, mirrors.retryForID != id, !state.cleanShutdown else { return }
        mirrors.retryForID = id
        guard mirrors.retry == nil else { return }
        mirrors.retry = scheduler.schedule(after: .seconds(1)) { [weak self] in
            self?.mirrors.retry = nil
            self?.enqueueMirrorRetry()
        }
    }

    /// One retry per timer or quit. If a prior uncertain write held a later runtime intent back, make
    /// that intent durable before attempting its settings copy.
    func retryVariantMirror() async {
        guard state.isLaunched, !mirrors.blocked else { return }
        await settingsWriting?.value
        guard await settleUncertainMirror() else { return }
        let desired = VariantMirror(state)
        if mirrors.durable != desired { await writeRuntimeState() }
        guard mirrors.durable == desired, desired != mirrors.confirmed else { return }
        writeSettings([.variants], schedulesRetry: false)
        await settingsWriting?.value
    }
}
