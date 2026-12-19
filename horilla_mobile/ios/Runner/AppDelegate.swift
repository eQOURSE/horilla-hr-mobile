import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let filesChannelName = "com.eqourse.work/files"

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let channel = FlutterMethodChannel(
      name: filesChannelName,
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { return }
      let args = call.arguments as? [String: Any]
      guard let filePath = args?["filePath"] as? String, !filePath.isEmpty else {
        result(FlutterError(code: "INVALID_ARGS", message: "Missing filePath.", details: nil))
        return
      }
      let fileUrl = URL(fileURLWithPath: filePath)
      switch call.method {
      case "savePdf", "openPdf", "sharePdf":
        DispatchQueue.main.async {
          self.presentShareSheet(for: fileUrl, result: result)
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func presentShareSheet(for fileUrl: URL, result: @escaping FlutterResult) {
    guard let root = window?.rootViewController else {
      result(FlutterError(code: "NO_VC", message: "Unable to locate root controller.", details: nil))
      return
    }
    let controller = UIActivityViewController(activityItems: [fileUrl], applicationActivities: nil)
    if let popover = controller.popoverPresentationController {
      popover.sourceView = root.view
      popover.sourceRect = CGRect(x: root.view.bounds.midX, y: root.view.bounds.midY, width: 0, height: 0)
      popover.permittedArrowDirections = []
    }
    root.present(controller, animated: true) {
      result(fileUrl.lastPathComponent)
    }
  }
}
