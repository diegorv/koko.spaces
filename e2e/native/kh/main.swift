import Foundation

// kh ("koko hands"): every physical input the e2e suite sends and every AX and CoreGraphics window read it
// needs (real-e2e Issue 04). Built by `bun run e2e:build`, outside Package.swift; only
// `e2e/src/drivers/kh.ts` calls it. Coordinates are CG points, origin at the main display's top-left.

/// Every subcommand as `(group, sub)`; `sub` is empty for one-word subcommands. `core/guard.ts` keeps the
/// same list, so an argv for anything else is refused before it is spawned.
let subcommands: [(String, String)] = [
    ("keys", "post"), ("keys", "text"), ("keys", "set-value"), ("keys", "prompt-key"),
    ("mouse", "drag"), ("mouse", "click"), ("mouse", "move"),
    ("windows", "list"), ("windows", "frame"), ("windows", "set-frame"), ("windows", "focus"), ("windows", "close"),
    ("windows", "minimize"), ("windows", "unminimize"), ("windows", "title"), ("windows", "focused"),
    ("windows", "controls"), ("windows", "press"), ("windows", "texts"), ("windows", "grab"),
    ("app", "list"), ("app", "activate"), ("app", "unsaved"),
    ("displays", ""), ("session", ""), ("release-all", ""), ("selftest", ""),
]

let usageText = """
    usage: kh <subcommand> …   one JSON object out; exit 0 ok, 1 failed, 3 refused, 64 usage
      kh keys post <combo> (--expect-window <cg> | --global | --pid <pid>) [--mod-events flags|flags-changed]
          (--pid may also come with --expect-window)
      kh keys text --koko-pid <pid> --prompt-title <title> <text>
      kh keys set-value --koko-pid <pid> --prompt-title <title> <text>
      kh keys prompt-key return|esc --koko-pid <pid> --prompt-title <title>
      kh mouse drag --window <cg> --from x,y --to x,y [--kind move|edge] [--shift none|hold|phases:<list>]
          [--watch-pid <pid>] [--allow-protected] [--down-ms 150] [--first-step 6] [--max-step 8] [--step-ms 16]
          [--dwell-ms 250] [--shift-up-ms 200] [--follow-after 3]
      kh mouse click (--desktop x,y | --dock x,y --item <name>)
      kh mouse move x,y
      kh windows list [--pid <pid>] [--titles]
      kh windows frame <cg>
      kh windows set-frame <cg> x y [w h]
      kh windows focus <cg> [--cap-ms 2000]
      kh windows close <cg>
      kh windows minimize <cg>
      kh windows unminimize <cg>
      kh windows title <cg>
      kh windows focused
      kh windows controls --pid <pid>
      kh windows press --pid <pid> --window-title <title> --button <title>
      kh windows texts --pid <pid> [--watch-ms <ms>] [--every-ms 50]
      kh windows grab <cg> --kind titlebar|edge:left|edge:right|edge:top|edge:bottom [--electron]
      kh app list
      kh app activate --pid <pid> [--cap-ms 2000]
      kh app unsaved --pid <pid>
      kh displays
      kh session
      kh release-all
      kh selftest
    """

/// Runs the subcommand `argv` names and returns its JSON object.
func dispatch(_ argv: [String]) throws -> [String: Any] {
    guard let group = argv.first else { throw KhExit.usage(usageText) }
    let rest = Array(argv.dropFirst())
    switch group {
    case "keys": return try keysCommand(rest)
    case "mouse": return try mouseCommand(rest)
    case "windows": return try windowsCommand(rest)
    case "app": return try appCommand(rest)
    case "displays":
        _ = try Args(rest).exactly(0, "no arguments")
        return displaysCommand()
    case "session":
        _ = try Args(rest).exactly(0, "no arguments")
        return sessionCommand()
    case "release-all":
        _ = try Args(rest).exactly(0, "no arguments")
        return ["ok": true, "released": releaseAll()]
    case "selftest":
        _ = try Args(rest).exactly(0, "no arguments")
        return runSelfTest()
    default: throw KhExit.usage("unknown subcommand \(group)\n\(usageText)")
    }
}

installReleaseHandlers()
do {
    let result = try dispatch(Array(CommandLine.arguments.dropFirst()))
    emit(result)
    // Only a selftest with failed rows replies ok false; its failures are in the reply.
    exit((result["ok"] as? Bool) == false ? 1 : 0)
} catch KhExit.usage(let detail) {
    emit(["ok": false, "error": "usage", "detail": detail])
    exit(64)
} catch KhExit.refused(let code, let detail) {
    releaseHeld()
    FileHandle.standardError.write(Data("kh: REFUSED \(code)\n".utf8))
    emit(["ok": false, "refused": code, "detail": detail])
    exit(3)
} catch KhExit.failed(let error, let detail) {
    releaseHeld()
    emit(["ok": false, "error": error, "detail": detail])
    exit(1)
} catch {
    releaseHeld()
    emit(["ok": false, "error": "failed", "detail": "\(error)"])
    exit(1)
}
