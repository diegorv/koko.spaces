import AppKit
import ApplicationServices
import Foundation

// `kh app`: the running apps, the suite's ⌘Tab stand-in (`NSRunningApplication.activate`, spec "Decisions
// the implementer takes"), and what an unsaved-work check reads of an app's windows (real-e2e Issue 05).

/// The AX attributes that may carry an edited mark, tried in order; the first that answers wins. Names
/// from memory until Issue 07's probe records which one each app sets.
let editedAttributes = ["AXDocumentEdited", "AXEdited"]

/// Whether `kh app activate` may bring the app with this bundle id forward. Herdr and T3 Code never are.
func activateVerdict(bundle: String?) -> Verdict {
    isProtected(bundle: bundle) ? .refuse("protected_app") : .allow
}

private func policyName(_ p: NSApplication.ActivationPolicy) -> String {
    switch p {
    case .regular: "regular"
    case .accessory: "accessory"
    case .prohibited: "prohibited"
    @unknown default: "prohibited"
    }
}

private func pidOption(_ argv: [String], valued: Set<String> = []) throws -> (pid_t, Args) {
    let a = try Args(argv, valued: valued.union(["pid"]))
    _ = try a.exactly(0, "only options")
    return (try parsePid(try a.required("pid")), a)
}

private func appList(_ argv: [String]) throws -> [String: Any] {
    _ = try Args(argv).exactly(0, "no arguments")
    let apps = NSWorkspace.shared.runningApplications.map { app -> [String: Any] in
        [
            "pid": Int(app.processIdentifier), "bundle": orNull(bundleOf(app.processIdentifier)), "name": orNull(app.localizedName),
            "activationPolicy": policyName(app.activationPolicy),
        ]
    }
    return ["apps": apps]
}

private func frontmostJSON() -> [String: Any] {
    let front = NSWorkspace.shared.frontmostApplication
    return ["pid": orNull(front.map { Int($0.processIdentifier) }), "bundle": orNull(front.flatMap { bundleOf($0.processIdentifier) })]
}

private func appActivate(_ argv: [String]) throws -> [String: Any] {
    let (pid, a) = try pidOption(argv, valued: ["cap-ms"])
    let capMs = try a.int("cap-ms") ?? 2000
    guard let app = NSRunningApplication(processIdentifier: pid) else { throw KhExit.failed("not found", detail: ["pid": Int(pid)]) }
    if case .refuse(let code) = activateVerdict(bundle: bundleOf(pid)) {
        throw KhExit.refused(code, detail: ["pid": Int(pid), "bundle": orNull(bundleOf(pid))])
    }
    _ = app.activate()
    let deadline = Date().addingTimeInterval(Double(capMs) / 1000)
    repeat {
        if NSWorkspace.shared.frontmostApplication?.processIdentifier == pid { return ["ok": true, "frontmost": frontmostJSON()] }
        // The run loop has to turn for NSWorkspace to see the new front app.
        RunLoop.current.run(until: Date().addingTimeInterval(0.05))
    } while Date() < deadline
    throw KhExit.failed("failed", detail: ["frontmost": frontmostJSON(), "capMs": capMs])
}

private func unsavedJSON(_ w: AXUIElement) -> [String: Any] {
    let subrole = attr(w, kAXSubroleAttribute) as? String
    let sheet = elements(attr(w, kAXChildrenAttribute)).contains { (attr($0, kAXRoleAttribute) as? String) == "AXSheet" }
    var edited: Bool?
    var editedAttr: String?
    for name in editedAttributes {
        if let v = attr(w, name) as? Bool {
            edited = v
            editedAttr = name
            break
        }
    }
    return [
        "id": orNull(axWindowID(w).map { Int($0) }), "subrole": orNull(subrole), "sheet": sheet,
        "dialog": subrole == "AXDialog" || subrole == "AXSystemDialog", "edited": orNull(edited), "editedAttr": orNull(editedAttr),
    ]
}

private func appUnsaved(_ argv: [String]) throws -> [String: Any] {
    let (pid, _) = try pidOption(argv)
    guard NSRunningApplication(processIdentifier: pid) != nil else { throw KhExit.failed("not found", detail: ["pid": Int(pid)]) }
    return ["pid": Int(pid), "windows": elements(attr(appElement(pid), kAXWindowsAttribute)).map(unsavedJSON)]
}

func appCommand(_ argv: [String]) throws -> [String: Any] {
    guard let sub = argv.first else { throw KhExit.usage("kh app needs a subcommand\n\(usageText)") }
    let rest = Array(argv.dropFirst())
    switch sub {
    case "list": return try appList(rest)
    case "activate": return try appActivate(rest)
    case "unsaved": return try appUnsaved(rest)
    default: throw KhExit.usage("unknown subcommand app \(sub)\n\(usageText)")
    }
}
