import ApplicationServices
import CoreGraphics
import Foundation

extension AccessibilityWorker {
    /// The bundle URL of the application item at `point` (top-left
    /// coordinates), asked of this worker's app, the Dock, on its thread; nil
    /// over anything else (a folder, the Trash, a gap) or when a read fails.
    package func applicationDockItemURL(at point: CGPoint) async throws -> URL? {
        try await run { dock in
            var element: AXUIElement?
            guard AXUIElementCopyElementAtPosition(dock, Float(point.x), Float(point.y), &element) == .success,
                let element
            else { return nil }
            var subrole: CFTypeRef?
            var url: CFTypeRef?
            guard AXUIElementCopyAttributeValue(element, kAXSubroleAttribute as CFString, &subrole) == .success,
                subrole as? String == "AXApplicationDockItem",
                AXUIElementCopyAttributeValue(element, kAXURLAttribute as CFString, &url) == .success
            else { return nil }
            return url as? URL
        }
    }
}
