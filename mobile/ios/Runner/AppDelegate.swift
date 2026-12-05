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
      DispatchQueue.main.async {
        let store = WKWebsiteDataStore.default().httpCookieStore
        switch call.method {
        case "getYoutubeCookies":
          store.getAllCookies { cookies in
            let now = Date()
            // Keep only non-expired cookies that would actually be sent to music.youtube.com.
            // Never mix google.com / accounts.google.com cookies, as they share names like
            // SAPISID / SID / __Secure-3PSID with different values and break YouTube auth.
            let matching = cookies.filter { cookie in
              if let expires = cookie.expiresDate, expires < now {
                return false
              }
              return Self.domainMatches(host: "music.youtube.com", domain: cookie.domain)
            }
            // Deduplicate by name, preferring the more specific host (music.youtube.com over .youtube.com).
            var byName: [String: HTTPCookie] = [:]
            for cookie in matching {
              if let existing = byName[cookie.name] {
                let existingLen = existing.domain.trimmingCharacters(in: CharacterSet(charactersIn: ".")).count
                let candidateLen = cookie.domain.trimmingCharacters(in: CharacterSet(charactersIn: ".")).count
                if candidateLen >= existingLen {
                  byName[cookie.name] = cookie
                }
              } else {
                byName[cookie.name] = cookie
              }
            }
            let header = byName.values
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

  private static func domainMatches(host: String, domain: String) -> Bool {
    let cleanDomain = domain
      .trimmingCharacters(in: CharacterSet(charactersIn: "."))
      .lowercased()
    let cleanHost = host.lowercased()
    return !cleanDomain.isEmpty && (cleanHost == cleanDomain || cleanHost.hasSuffix(".\(cleanDomain)"))
  }
}
