import Foundation
import CoreGraphics

/// Keep a restored frame reachable on a current display. A display smaller
/// than the minimum cannot contain the entire window; keep its top edge visible.
func reachableWindowFrame(_ frame: CGRect, screens: [CGRect], minimum: CGSize) -> CGRect? {
  let usable = screens.filter {
    $0.origin.x.isFinite && $0.origin.y.isFinite &&
    $0.width.isFinite && $0.height.isFinite && $0.width > 0 && $0.height > 0
  }
  guard !usable.isEmpty, minimum.width.isFinite, minimum.height.isFinite,
        minimum.width > 0, minimum.height > 0 else { return nil }
  let valid = frame.origin.x.isFinite && frame.origin.y.isFinite &&
    frame.width.isFinite && frame.height.isFinite && frame.width > 0 && frame.height > 0
  let target = valid ? usable.max { a, b in
    let ia = a.intersection(frame), ib = b.intersection(frame)
    let aa = ia.isNull ? 0 : ia.width * ia.height
    let ab = ib.isNull ? 0 : ib.width * ib.height
    return aa < ab
  }! : usable[0]
  let width = max(minimum.width, min(valid ? frame.width : minimum.width, target.width))
  let height = max(minimum.height, min(valid ? frame.height : minimum.height, target.height))
  let x = min(max(valid ? frame.minX : target.minX, target.minX),
              max(target.minX, target.maxX - width))
  let y = min(max(valid ? frame.minY : target.maxY - height, target.minY),
              target.maxY - height)
  return CGRect(x: x, y: y, width: width, height: height)
}
