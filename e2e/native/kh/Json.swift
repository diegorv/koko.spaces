import CoreGraphics
import Foundation

// kh's contract with `e2e/src/drivers/kh.ts`: argv in, exactly one JSON object out, and the exit code says
// which kind of object it is (0 ok, 1 failed or not found, 3 refused, 64 usage).

/// How a subcommand ends when it does not return its own result.
enum KhExit: Error {
    /// Exit 64: the harness asked for something kh does not take.
    case usage(String)
    /// Exit 1: kh tried and it did not work, or the window is not there.
    case failed(String, detail: Any)
    /// Exit 3: a safety rule said no; `code` is one of the Issue's refusal codes.
    case refused(String, detail: [String: Any])
}

/// Writes `object` as one line of sorted-key JSON on stdout.
func emit(_ object: [String: Any]) {
    let fallback = Data(#"{"error":"kh could not encode its output","ok":false}"#.utf8)
    var data = fallback
    if JSONSerialization.isValidJSONObject(object),
        let encoded = try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys, .withoutEscapingSlashes])
    {
        data = encoded
    }
    FileHandle.standardOutput.write(data + Data("\n".utf8))
}

/// `NSNull` for a missing value: a Swift `nil` inside `[String: Any]` is not valid JSON.
func orNull(_ value: Any?) -> Any {
    value ?? NSNull()
}

func rectJSON(_ r: CGRect) -> [String: Any] {
    ["x": Double(r.minX), "y": Double(r.minY), "w": Double(r.width), "h": Double(r.height)]
}

func pointJSON(_ p: CGPoint) -> [String: Any] {
    ["x": Double(p.x), "y": Double(p.y)]
}

func epochMs(_ date: Date = Date()) -> Double {
    (date.timeIntervalSince1970 * 1000).rounded()
}

/// One subcommand's arguments: operands, `--name value` options and bare `--flag`s. An option the
/// subcommand does not list is a usage error, so a flag meant for another subcommand never slips through.
/// Everything after `--` is an operand.
struct Args {
    private(set) var operands: [String] = []
    private(set) var values: [String: String] = [:]
    private(set) var flags: Set<String> = []

    init(_ argv: [String], valued: Set<String> = [], bare: Set<String> = []) throws {
        var i = 0
        var onlyOperands = false
        while i < argv.count {
            let a = argv[i]
            i += 1
            if onlyOperands || !a.hasPrefix("--") {
                operands.append(a)
                continue
            }
            if a == "--" {
                onlyOperands = true
                continue
            }
            let name = String(a.dropFirst(2))
            if valued.contains(name) {
                guard i < argv.count else { throw KhExit.usage("\(a) needs a value") }
                guard values[name] == nil else { throw KhExit.usage("\(a) is given twice") }
                values[name] = argv[i]
                i += 1
            } else if bare.contains(name) {
                flags.insert(name)
            } else {
                throw KhExit.usage("unknown option \(a)")
            }
        }
    }

    func has(_ flag: String) -> Bool { flags.contains(flag) }

    func required(_ name: String) throws -> String {
        guard let v = values[name] else { throw KhExit.usage("--\(name) is required") }
        return v
    }

    func int(_ name: String) throws -> Int? {
        guard let v = values[name] else { return nil }
        guard let n = Int(v) else { throw KhExit.usage("--\(name) takes an integer, not \(v)") }
        return n
    }

    func double(_ name: String) throws -> Double? {
        guard let v = values[name] else { return nil }
        guard let n = Double(v), n.isFinite else { throw KhExit.usage("--\(name) takes a number, not \(v)") }
        return n
    }

    /// Exactly `count` operands, or a usage error naming `what`.
    func exactly(_ count: Int, _ what: String) throws -> [String] {
        guard operands.count == count else { throw KhExit.usage("expected \(what)") }
        return operands
    }
}

/// `x,y` in CG points.
func parsePoint(_ text: String) throws -> CGPoint {
    let parts = text.split(separator: ",", omittingEmptySubsequences: false)
    guard parts.count == 2, let x = Double(parts[0]), let y = Double(parts[1]), x.isFinite, y.isFinite else {
        throw KhExit.usage("a point is x,y, not \(text)")
    }
    return CGPoint(x: x, y: y)
}

func parseWindowID(_ text: String) throws -> CGWindowID {
    guard let id = CGWindowID(text) else { throw KhExit.usage("a window is its CG id, not \(text)") }
    return id
}

func parsePid(_ text: String) throws -> pid_t {
    guard let pid = pid_t(text), pid > 0 else { throw KhExit.usage("a pid is a positive integer, not \(text)") }
    return pid
}
