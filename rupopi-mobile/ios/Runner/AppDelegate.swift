import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self as UNUserNotificationCenterDelegate
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let shareChannel = FlutterMethodChannel(
      name: "rupopi/social_share",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    shareChannel.setMethodCallHandler { call, result in
      switch call.method {
      case "canShareToInstagramStory":
        guard let url = URL(string: "instagram-stories://share") else {
          result(false)
          return
        }
        result(UIApplication.shared.canOpenURL(url))
      case "shareToInstagramStory":
        guard
          let args = call.arguments as? [String: Any],
          let url = URL(string: "instagram-stories://share?source_application=rupopi"),
          UIApplication.shared.canOpenURL(url)
        else {
          result(false)
          return
        }
        var pasteboardItems: [String: Any] = [:]
        if let bgPath = args["backgroundPath"] as? String,
           let bgData = try? Data(contentsOf: URL(fileURLWithPath: bgPath)) {
          pasteboardItems["com.instagram.sharedSticker.backgroundImage"] = bgData
        }
        if let stickerPath = args["stickerPath"] as? String,
           let stickerData = try? Data(contentsOf: URL(fileURLWithPath: stickerPath)) {
          pasteboardItems["com.instagram.sharedSticker.stickerImage"] = stickerData
        }
        if let top = args["topColor"] as? String {
          pasteboardItems["com.instagram.sharedSticker.backgroundTopColor"] = top
        }
        if let bottom = args["bottomColor"] as? String {
          pasteboardItems["com.instagram.sharedSticker.backgroundBottomColor"] = bottom
        }
        let options: [UIPasteboard.OptionsKey: Any] = [
          .expirationDate: Date().addingTimeInterval(60 * 5)
        ]
        UIPasteboard.general.setItems([pasteboardItems], options: options)
        UIApplication.shared.open(url, options: [:]) { opened in
          result(opened)
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}
