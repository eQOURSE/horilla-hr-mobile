import AudioToolbox
import Flutter
import UIKit
import UniformTypeIdentifiers
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, UNUserNotificationCenterDelegate, UIDocumentPickerDelegate, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
  private let filesChannelName = "com.eqourse.work/files"
  private let notifChannelName = "com.eqourse.work/notifications"
  private var pendingFileResult: FlutterResult?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    if #available(iOS 14.0, *) {
      completionHandler([.banner, .sound, .badge])
    } else {
      completionHandler([.alert, .sound, .badge])
    }
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let messenger = engineBridge.applicationRegistrar.messenger()
    let filesChannel = FlutterMethodChannel(name: filesChannelName, binaryMessenger: messenger)
    filesChannel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { return }
      let args = call.arguments as? [String: Any]
      switch call.method {
      case "savePdf", "openPdf", "sharePdf":
        guard let filePath = args?["filePath"] as? String, !filePath.isEmpty else {
          result(FlutterError(code: "INVALID_ARGS", message: "Missing filePath.", details: nil))
          return
        }
        let fileUrl = URL(fileURLWithPath: filePath)
        DispatchQueue.main.async {
          self.presentShareSheet(for: fileUrl, result: result)
        }
      case "pickAttachment":
        guard self.pendingFileResult == nil else {
          result(FlutterError(code: "BUSY", message: "Picker already open.", details: nil))
          return
        }
        self.pendingFileResult = result
        let allowPdf = args?["allowPdf"] as? Bool ?? true
        DispatchQueue.main.async {
          self.presentDocumentPicker(allowPdf: allowPdf)
        }
      case "capturePhoto":
        guard self.pendingFileResult == nil else {
          result(FlutterError(code: "BUSY", message: "Camera already open.", details: nil))
          return
        }
        self.pendingFileResult = result
        DispatchQueue.main.async {
          self.presentImagePicker()
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    let notifChannel = FlutterMethodChannel(name: notifChannelName, binaryMessenger: messenger)
    notifChannel.setMethodCallHandler { call, result in
      let args = call.arguments as? [String: Any]
      switch call.method {
      case "ensurePermission":
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
          DispatchQueue.main.async { result(granted) }
        }
      case "showNotification":
        let id = args?["id"] as? Int ?? Int(Date().timeIntervalSince1970)
        let title = args?["title"] as? String ?? "eQOURSE Work"
        let body = args?["body"] as? String ?? ""
        if body.isEmpty {
          result(false)
          return
        }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 0.2, repeats: false)
        let request = UNNotificationRequest(identifier: "eqourse-work-\(id)", content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request) { err in
          DispatchQueue.main.async { result(err == nil) }
        }
      case "playSound":
        AudioServicesPlaySystemSound(1007)
        result(true)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func presentDocumentPicker(allowPdf: Bool) {
    guard let root = window?.rootViewController else {
      pendingFileResult?(nil)
      pendingFileResult = nil
      return
    }
    var types: [UTType] = [.image]
    if allowPdf { types.append(.pdf) }
    let picker = UIDocumentPickerViewController(forOpeningContentTypes: types, asCopy: true)
    picker.delegate = self
    picker.allowsMultipleSelection = false
    root.present(picker, animated: true)
  }

  private func presentImagePicker() {
    guard let root = window?.rootViewController else {
      pendingFileResult?(nil)
      pendingFileResult = nil
      return
    }
    let picker = UIImagePickerController()
    picker.delegate = self
    picker.sourceType = UIImagePickerController.isSourceTypeAvailable(.camera) ? .camera : .photoLibrary
    root.present(picker, animated: true)
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    pendingFileResult?(nil)
    pendingFileResult = nil
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    let callback = pendingFileResult
    pendingFileResult = nil
    guard let url = urls.first else {
      callback?(nil)
      return
    }
    let attrs = try? FileManager.default.attributesOfItem(atPath: url.path)
    let size = (attrs?[.size] as? NSNumber)?.intValue ?? 0
    callback?(["path": url.path, "name": url.lastPathComponent, "size": size, "mimeType": "application/octet-stream"])
  }

  func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
    picker.dismiss(animated: true)
    pendingFileResult?(nil)
    pendingFileResult = nil
  }

  func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
    picker.dismiss(animated: true)
    let callback = pendingFileResult
    pendingFileResult = nil
    guard let image = info[.originalImage] as? UIImage,
          let data = image.jpegData(compressionQuality: 0.88) else {
      callback?(nil)
      return
    }
    let name = "receipt_\(Int(Date().timeIntervalSince1970)).jpg"
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
    do {
      try data.write(to: url)
      callback?(["path": url.path, "name": name, "size": data.count, "mimeType": "image/jpeg"])
    } catch {
      callback?(nil)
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
