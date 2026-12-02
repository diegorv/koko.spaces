import Foundation
import KokoCore
import Testing

struct KokoCommandHelpTests {
    private static let commands = [
        "state", "log", "ping", "switch", "move-workspace", "swap", "send", "zone", "focus", "focus-display",
        "rename", "renumber", "delete", "show-all", "new", "templates", "template", "variant", "save",
        "variant-add", "variant-rename", "variant-delete", "seat", "unseat", "rules", "rule-set", "rule-remove",
        "prefer",
    ]

    private func run(_ arguments: [String]) -> KokoCommand.Outcome {
        KokoCommand.run(
            arguments: arguments, stateFilePath: "/unused/state.json",
            readStateFile: {
                Issue.record("Help and usage errors must not read the state file")
                return nil
            }, appName: { _ in nil }, version: AppVersion(shortVersion: nil, build: nil),
            ask: { _ in
                Issue.record("Help and usage errors must not contact the app")
                return .notRunning
            })
    }

    @Test(arguments: [["--help"], ["-h"], ["help"], ["help", "--help"], ["help", "-h"]])
    func `the overview groups all commands and lists common options once`(arguments: [String]) {
        let result = run(arguments)
        #expect(result.status == 0)
        #expect(result.error.isEmpty)
        #expect(result.output == KokoCommand.help)
        #expect(result.output.split(separator: "\n", omittingEmptySubsequences: false).count <= 60)
        for command in Self.commands {
            #expect(result.output.contains("  \(command) "))
        }
        for heading in ["Inspect:", "Workspaces:", "Windows and displays:", "Layouts:", "App rules:"] {
            #expect(result.output.contains(heading))
        }
        for option in ["--dry-run", "--if-rev", "--json"] {
            #expect(result.output.components(separatedBy: option).count == 2)
        }
        #expect(!result.output.contains("acted.workspace"))
        #expect(result.output.contains("koko help protocol"))
        #expect(result.output.contains("koko help modes"))
        #expect(result.output.hasSuffix("\n"))
    }

    @Test(arguments: commands)
    func `each command has its own offline help with examples and equivalent aliases`(command: String) {
        let result = run([command, "--help"])
        #expect(result.status == 0)
        #expect(result.error.isEmpty)
        #expect(result.output != KokoCommand.help)
        #expect(result.output.contains("Usage: koko \(command)"))
        #expect(result.output.components(separatedBy: "Usage:").count == 2)
        #expect(result.output.contains("Examples:\n"))
        #expect(result.output.contains("koko help protocol"))
        #expect(result.output.split(separator: "\n").count < 50)
        #expect(result.output.hasSuffix("\n"))
        #expect(run([command, "-h"]) == result)
        #expect(run(["help", command]) == result)
    }

    @Test func `arrangement help lists show with its optional combination`() {
        let result = run(["arrangement", "--help"])

        #expect(result.status == 0)
        #expect(result.output.contains("Usage: koko arrangement list | show [<combination>] | save"))
        #expect(result.output.contains("koko arrangement show\n"))
        #expect(result.output.split(separator: "\n").count < 50)
    }

    @Test(arguments: ["move-workspace", "swap", "delete", "new"])
    func `display scoped help keeps the required selector explicit`(command: String) {
        let result = run([command, "--help"]).output.replacingOccurrences(of: "\n", with: " ")
        #expect(result.contains("--display <display>"))
        #expect(!result.contains("[--display"))
        #expect(result.contains("--display is required"))
        #expect(result.contains("focused"))
        #expect(result.contains("1-n in the order of koko state's displays (main first)"))
        #expect(!result.contains("reading order"))
    }

    @Test func `switch help describes the switch without --display and its display selectors`() {
        let result = run(["switch", "--help"]).output.replacingOccurrences(of: "\n", with: " ")
        #expect(result.contains("Usage: koko switch <workspace> [--display <display>] [options]"))
        #expect(!result.contains("--display is required"))
        #expect(result.contains("a hidden one is shown on its own display"))
        #expect(result.contains("when another display shows it, the keyboard goes there"))
        #expect(result.contains("build mode and the name prompt there end (the reply's ended names them)"))
        #expect(result.contains("The mouse pointer never moves."))
        #expect(!result.contains("The focused display is never read"))
        #expect(result.contains("koko switch 3 "))
        #expect(result.contains("focused"))
        #expect(result.contains("1-n in the order of koko state's displays (main first)"))
        #expect(!result.contains("reading order"))
    }

    @Test(arguments: [
        "template", "variant", "save", "variant-add", "variant-rename", "variant-delete", "seat", "unseat",
    ])
    func `workspace scoped help explains shown and hidden targets`(command: String) {
        let prose = run([command, "--help"]).output.replacingOccurrences(of: "\n", with: " ")
        #expect(prose.contains("--workspace <workspace>"))
        #expect(prose.contains("--workspace is required"))
        #expect(prose.contains("shown or hidden"))
        #expect(prose.contains("takes no --display"))
    }

    @Test(arguments: ["send", "zone"])
    func `window commands explain explicit keys and front window focus`(command: String) {
        let prose = run([command, "--help"]).output.replacingOccurrences(of: "\n", with: " ")
        #expect(prose.contains("--window <key|front>"))
        #expect(prose.contains("--window is required"))
        #expect(prose.contains("windows[].key"))
        #expect(prose.contains("without moving keyboard focus"))
        #expect(prose.contains("may be your terminal"))
        #expect(prose.contains("Agents should use a key"))
        #expect(!prose.contains("Usage: koko rule-set"))
    }

    @Test func `destructive help describes confirmation and a preview`() {
        for command in ["delete", "variant-delete"] {
            let prose = run([command, "--help"]).output.replacingOccurrences(of: "\n", with: " ")
            #expect(prose.contains("--yes confirms deletion; you may omit it with --dry-run"))
        }
        let deletion = run(["delete", "--help"]).output.replacingOccurrences(of: "\n", with: " ")
        #expect(deletion.contains("--into is required"))
        #expect(deletion.contains("--display decides only keyboard focus"))
    }

    @Test(arguments: [
        ("state", "Saved data can lag the live desk"),
        ("switch", "use koko move-workspace or koko swap"),
        ("swap", "use koko move-workspace for a hidden one"),
        ("move-workspace", "fill that display with the lowest-numbered hidden workspace"),
        ("zone", "--seat also assigns the app"),
        ("variant", "--gather requires a shown workspace"),
        ("variant-delete", "without gathering"),
        ("focus-display", "changed false and focusOnly true"),
        ("rename", "names made only of digits are invalid"),
        ("rule-set", "Existing windows stay put"),
        ("state", "activeWorkspace is the id of the workspace it shows, not its number"),
        ("state", "windows[].zone is a zone id"),
        ("state", "Otherwise, unless it is leftAlone, it is parked, and its display is the display it was last on"),
        ("move-workspace", "the dry run's messages say it too"),
        ("renumber", "the other workspace's default name follows its new number"),
        ("prefer", "koko switch without --display"),
        ("prefer", "koko switch --display never reads it"),
        ("prefer", "a hidden workspace on its preferred display"),
        ("focus-display", "1-n in the order of koko state's displays (main first)"),
        ("prefer", "The preference is kept in the active profile; another profile keeps its own."),
    ])
    func `command help retains the operational constraints`(command: String, constraint: String) {
        let prose = run([command, "--help"]).output.replacingOccurrences(of: "\n", with: " ")
        #expect(prose.contains(constraint))
    }

    @Test func `protocol and modes are separate offline topics`() {
        let result = run(["help", "protocol"])
        #expect(result.status == 0)
        #expect(result.error.isEmpty)
        for field in [
            "acted.workspace", "acted.window", "acted.variant", "ended", "changed", "focusOnly", "--if-rev",
            "conflict.changed",
        ] {
            #expect(result.output.contains(field))
        }
        for code in ["0", "1", "2", "3", "4", "5", "69"] {
            #expect(result.output.contains(code))
        }
        #expect(result.output.contains("protocol mismatch or socket path too long"))
        let modes = run(["help", "modes"])
        #expect(modes.status == 0)
        #expect(modes.error.isEmpty)
        #expect(modes.output.contains("koko show-all --off"))
        #expect(modes.output.contains("Build mode ends"))
        #expect(modes.output.contains("⌃⌥⌘M"))
    }

    @Test(arguments: [["help", "missing"], ["help", "send", "extra"], ["missing", "--help"]])
    func `invalid help requests fail locally with the overview or relevant help`(arguments: [String]) {
        let result = run(arguments)
        #expect(result.status == 2)
        #expect(result.output.isEmpty)
        #expect(result.error.hasPrefix("koko: "))
        #expect(result.error.contains("Usage:"))
    }

    @Test func `usage errors show the affected command and preserve JSON output`() {
        let result = run(["send", "--json"])
        #expect(result.status == 2)
        #expect(result.error.contains("Usage: koko send"))
        #expect(!result.error.contains("Usage: koko <command>"))
        #expect(result.output.contains("\"code\":\"usage\""))
        #expect(run(["missing"]).error.hasSuffix(KokoCommand.help))
    }

    @Test func `help options after operands still select the command page`() {
        #expect(run(["send", "2", "-h"]) == run(["help", "send"]))
        #expect(run(["delete", "3", "--help"]) == run(["help", "delete"]))
    }
}
