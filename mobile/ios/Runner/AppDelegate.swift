import Flutter
import UIKit
import WebKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var cookieChannelRegistered = false

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    if let controller = window?.rootViewController as? FlutterViewController {
      registerCookieChannel(messenger: controller.binaryMessenger)
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    registerCookieChannel(messenger: engineBridge.applicationRegistrar.messenger())
  }

  private func registerCookieChannel(messenger: FlutterBinaryMessenger) {
    guard !cookieChannelRegistered else { return }
    cookieChannelRegistered = true

    let channel = FlutterMethodChannel(
      name: "ytm_rs/cookies",
      binaryMessenger: messenger
    )
    channel.setMethodCallHandler { call, result in
      let store = WKWebsiteDataStore.default().httpCookieStore
      switch call.method {
      case "getYoutubeCookies":
        store.getAllCookies { cookies in
          let filtered = cookies.filter { cookie in
            let domain = cookie.domain.lowercased()
            return domain.contains("youtube.com") || domain.contains("google.com")
          }
          let header = filtered
            .map { "\($0.name)=\($0.value)" }
            .joined(separator: "; ")
          result(header)
        }
      case "clearAllCookies":
        store.getAllCookies { cookies in
          let group = DispatchGroup()
          for cookie in cookies {
            group.enter()
            store.delete(cookie) {
              group.leave()
            }
          }
          group.notify(queue: .main) {
            result(nil)
          }
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}
