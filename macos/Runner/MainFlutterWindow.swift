import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
    // Keep native traffic lights and window dragging while letting Flutter
    // paint behind the titlebar, matching the sibling desktop window.
    self.titlebarAppearsTransparent = true
    self.titleVisibility = .hidden
    self.styleMask.insert(.fullSizeContentView)
    self.minSize = NSSize(width: 1153, height: 600)
    self.setFrameAutosaveName("YakiProMainWindow")
    constrainToDisplays()
    NotificationCenter.default.addObserver(
      self, selector: #selector(displayConfigurationChanged),
      name: NSApplication.didChangeScreenParametersNotification, object: nil)
  }

  @objc private func displayConfigurationChanged() {
    constrainToDisplays()
  }

  private func constrainToDisplays() {
    let screens = NSScreen.screens.map { $0.visibleFrame }
    if let frame = reachableWindowFrame(self.frame, screens: screens, minimum: self.minSize),
       frame != self.frame {
      self.setFrame(frame, display: true)
    }
  }
}
