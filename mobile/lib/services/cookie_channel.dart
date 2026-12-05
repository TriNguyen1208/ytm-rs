import 'package:flutter/services.dart';

/// Reads and clears WebView cookies (including HttpOnly session cookies) via
/// native platform channels on Android (`CookieManager`) and iOS (`WKHTTPCookieStore`).
class CookieChannel {
  static const MethodChannel _channel = MethodChannel('ytm_rs/cookies');

  static Future<String> getYoutubeCookies() async {
    try {
      final result = await _channel.invokeMethod<String>('getYoutubeCookies');
      return result ?? '';
    } on MissingPluginException {
      return '';
    }
  }

  static Future<void> clearAllCookies() async {
    try {
      await _channel.invokeMethod<void>('clearAllCookies');
    } on MissingPluginException {
      // Ignore on unsupported test hosts.
    }
  }
}
