// Prints how often each source file refers to a symbol defined in another
// source file, one "from<TAB>to<TAB>count" line per pair, read from an index
// store. Only files under the source folder count, so system and package
// symbols drop out. scripts/health.sh --coupling folds the lines into folders.
//
// Usage: coupling <libIndexStore.dylib> <index store> <source folder>

import Foundation
import IndexStore

@main
struct Coupling {
    static func main() async throws {
        let arguments = CommandLine.arguments
        guard arguments.count == 4 else {
            let usage = "usage: coupling <libIndexStore.dylib> <index store> <source folder>\n"
            FileHandle.standardError.write(Data(usage.utf8))
            exit(2)
        }
        let library = try await IndexStoreLibrary.at(dylibPath: URL(filePath: arguments[1]))
        let store = try library.indexStore(at: URL(filePath: arguments[2]))
        let sources = URL(filePath: arguments[3]).standardizedFileURL.path + "/"

        // A source file's record: the same one shows up in several units
        // (one per build of a target), so it is keyed by name.
        var recordFiles: [String: String] = [:]
        for unitName in store.unitNames(sorted: false).map({ $0.string }) {
            let unit = try store.unit(named: unitName)
            // IndexStoreSequence is no Sequence: forEach is its only way to iterate.
            // swift-format-ignore: ReplaceForEachWithForLoop
            unit.dependencies.forEach { dependency in
                if dependency.kind == .record {
                    let path = dependency.filePath.string
                    if path.hasPrefix(sources) {
                        recordFiles[dependency.name.string] = path
                    }
                }
                return .continue
            }
        }

        var definitions: [String: String] = [:]
        var references: [String: [String: Int]] = [:]
        for (recordName, path) in recordFiles {
            let record = try store.record(named: recordName)
            // swift-format-ignore: ReplaceForEachWithForLoop
            record.occurrences.forEach { occurrence in
                let usr = occurrence.symbol.usr.string
                if occurrence.roles.contains(.definition) {
                    definitions[usr] = path
                } else if occurrence.roles.contains(.reference) {
                    references[path, default: [:]][usr, default: 0] += 1
                }
                return .continue
            }
        }

        var pairs: [String: [String: Int]] = [:]
        for (from, symbols) in references {
            for (usr, count) in symbols {
                if let to = definitions[usr], to != from {
                    pairs[from, default: [:]][to, default: 0] += count
                }
            }
        }
        let root = String(sources.dropLast().split(separator: "/").dropLast().joined(separator: "/"))
        let relative = { (path: String) in String(path.dropFirst(root.count + 2)) }
        for from in pairs.keys.sorted() {
            for (to, count) in pairs[from]!.sorted(by: { $0.key < $1.key }) {
                print("\(relative(from))\t\(relative(to))\t\(count)")
            }
        }
    }
}
