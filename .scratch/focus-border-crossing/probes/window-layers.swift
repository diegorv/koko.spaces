import CoreGraphics
let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as! [[String: Any]]
for w in list {
  let layer = w[kCGWindowLayer as String] as! Int
  if layer > 25 { continue }
  let owner = w[kCGWindowOwnerName as String] as? String ?? "?"
  let b = w[kCGWindowBounds as String] as! [String: Any]
  print(layer, owner, (w[kCGWindowName as String] as? String ?? "").prefix(30), b["X"]!, b["Y"]!, b["Width"]!, b["Height"]!)
}
