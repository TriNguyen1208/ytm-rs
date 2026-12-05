import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:ytm_mobile/services/cookie_channel.dart';
import 'package:ytm_mobile/src/rust/api.dart';

class AuthService {
  static const _cookieKey = 'ytm_google_cookie';
  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  final ValueNotifier<AccountInfoDto?> account = ValueNotifier(null);
  final ValueNotifier<bool> busy = ValueNotifier(false);

  Future<void> restoreSession() async {
    try {
      if (await isLoggedIn()) {
        // Keep the UI signed in immediately even if network metadata fetch fails
        // temporarily on startup (e.g. switching Wi-Fi / 5G).
        account.value ??= const AccountInfoDto(isPremium: false);
        try {
          final info = await getAccountInfo();
          if (info != null) {
            account.value = info;
          }
        } catch (e) {
          debugPrint('getAccountInfo warning (keeping signed-in state): $e');
        }
        return;
      }
      // One-time migration from legacy Keychain storage; afterwards Rust's vault
      // is the single source of truth so rotated cookies are never overwritten
      // by stale unrotated cookies (which causes Google to revoke the session).
      final savedCookie = await _storage.read(key: _cookieKey);
      if (savedCookie != null && savedCookie.trim().isNotEmpty) {
        account.value = await setGoogleCookies(cookieHeader: savedCookie);
        await _storage.delete(key: _cookieKey);
      }
    } catch (e) {
      debugPrint('restoreSession warning: $e');
    }
  }

  Future<AccountInfoDto> signInWithCookies(String cookieHeader) async {
    busy.value = true;
    try {
      final info = await setGoogleCookies(cookieHeader: cookieHeader);
      // Clear WebView cookies immediately after handing the session to Rust
      // (mirrors desktop's `login::forget`), and remove any stale Keychain copy
      // so only Rust's rotated vault keeps this session alive.
      await _storage.delete(key: _cookieKey).catchError((_) {});
      await CookieChannel.clearAllCookies();
      account.value = info;
      return info;
    } finally {
      busy.value = false;
    }
  }

  Future<void> signOut() async {
    busy.value = true;
    try {
      await logout();
      await _storage.delete(key: _cookieKey).catchError((_) {});
      await CookieChannel.clearAllCookies();
      account.value = null;
    } finally {
      busy.value = false;
    }
  }

  Future<void> refreshAccount() async {
    if (await isLoggedIn()) {
      account.value ??= const AccountInfoDto(isPremium: false);
      try {
        final info = await getAccountInfo();
        if (info != null) {
          account.value = info;
        }
      } catch (e) {
        debugPrint('refreshAccount warning: $e');
      }
    } else {
      account.value = null;
    }
  }
}
