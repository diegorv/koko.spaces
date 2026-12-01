import AppKit
import Foundation

let testID = CommandLine.arguments[1]
let shouldHold = CommandLine.arguments[2] == "hold"
let accepted = SingleInstance.launch(detector: LiveInstanceDetector(bundleID: testID)) {
    let instance = NSApplication.shared
    _ = instance.setActivationPolicy(.prohibited)
    let line = "admitted=1 bundle=\(Bundle.main.bundleIdentifier ?? "nil") registered=\(NSRunningApplication.current.bundleIdentifier ?? "nil")\n"
    FileHandle.standardOutput.write(Data(line.utf8))
    if shouldHold { _ = FileHandle.standardInput.readDataToEndOfFile() }
}
if !accepted { print("admitted=0") }
