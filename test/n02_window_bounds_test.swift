import Foundation
import CoreGraphics

@main struct WindowBoundsTest {
  static func main() {
    let minimum = CGSize(width: 1153, height: 600)
    let main = CGRect(x: 0, y: 0, width: 1440, height: 900)
    let second = CGRect(x: 1440, y: 0, width: 1920, height: 1080)
    func check(_ actual: CGRect?, _ expected: CGRect) {
      precondition(actual == expected, "Expected \(expected), got \(String(describing: actual))")
    }
    // Fake preferences simulate a saved frame and preserve unrelated values.
    let saved = CGRect(x: 1600, y: 100, width: 1200, height: 700)
    var preferences: [String: Any] = ["frame": saved, "other": "preserved"]
    let restored = preferences["frame"] as! CGRect
    check(reachableWindowFrame(restored, screens: [main, second], minimum: minimum), saved)
    check(reachableWindowFrame(saved, screens: [main], minimum: minimum),
          CGRect(x: 240, y: 100, width: 1200, height: 700))
    check(reachableWindowFrame(CGRect(x: -900, y: -700, width: 100, height: 50), screens: [main], minimum: minimum),
          CGRect(x: 0, y: 0, width: 1153, height: 600))
    check(reachableWindowFrame(CGRect(x: CGFloat.nan, y: 0, width: 1, height: 1), screens: [main], minimum: minimum),
          CGRect(x: 0, y: 300, width: 1153, height: 600))
    check(reachableWindowFrame(CGRect(x: 0, y: 0, width: 1600, height: 1000), screens: [main], minimum: minimum), main)
    check(reachableWindowFrame(saved, screens: [CGRect(x: 0, y: 0, width: 800, height: 500)], minimum: minimum),
          CGRect(x: 0, y: -100, width: 1153, height: 600))
    precondition(reachableWindowFrame(saved, screens: [], minimum: minimum) == nil)
    let resized = CGRect(x: 80, y: 40, width: 1300, height: 800)
    preferences["frame"] = resized
    check(reachableWindowFrame(preferences["frame"] as! CGRect, screens: [main], minimum: minimum), resized)
    precondition(preferences["other"] as? String == "preserved")
    print("Window bounds fixtures passed")
  }
}
