import Cocoa
import FlutterMacOS
import StoreKit

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    self.contentViewController = flutterViewController

    // Open large (1440x900), never bigger than the screen, centred on it.
    let visible = (self.screen ?? NSScreen.main)?.visibleFrame
      ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
    let width = min(1440, visible.width * 0.92)
    let height = min(900, visible.height * 0.92)
    let windowFrame = NSRect(
      x: visible.midX - width / 2,
      y: visible.midY - height / 2,
      width: width,
      height: height)
    self.setFrame(windowFrame, display: true)
    self.minSize = NSSize(width: 1024, height: 680)

    RegisterGeneratedPlugins(registry: flutterViewController)
    InstallSourceChannel.register(messenger: flutterViewController.engine.binaryMessenger)

    super.awakeFromNib()
  }
}

/// The `synapse/install_source` channel (store-only install, migration 20270512010100): an App Store copy (one with
/// an App Store receipt) sends the App Store's signed AppTransaction, which the lease function verifies against
/// Apple's root; any other copy (the .dmg or .zip) is `direct`. The receipt is checked first so a direct copy never
/// asks the user to sign in to the App Store.
enum InstallSourceChannel {
  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "synapse/install_source", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard call.method == "read" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let receipt = Bundle.main.appStoreReceiptURL,
            FileManager.default.fileExists(atPath: receipt.path) else {
        result(["source": "direct"])
        return
      }
      if #available(macOS 13.0, *) {
        Task {
          var answer: [String: String] = ["source": "appstore"]
          if let verification = try? await AppTransaction.shared {
            answer["app_transaction"] = verification.jwsRepresentation
          }
          DispatchQueue.main.async { result(answer) }
        }
      } else {
        result(["source": "appstore"])
      }
    }
  }
}
