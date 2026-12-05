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
        account.value = await getAccountInfo();
        return;
      }
      final savedCookie = await _storage.read(key: _cookieKey);
      if (savedCookie != null && savedCookie.trim().isNotEmpty) {
        account.value = await setGoogleCookies(cookieHeader: savedCookie);
      }
    } catch (e) {
      debugPrint('restoreSession warning: $e');
    }
  }

  Future<AccountInfoDto> signInWithCookies(String cookieHeader) async {
    busy.value = true;
    try {
      final info = await setGoogleCookies(cookieHeader: cookieHeader);
      await _storage.write(key: _cookieKey, value: cookieHeader);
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
      await _storage.delete(key: _cookieKey);
      await CookieChannel.clearAllCookies();
      account.value = null;
    } finally {
      busy.value = false;
    }
  }

  Future<void> refreshAccount() async {
    if (await isLoggedIn()) {
      account.value = await getAccountInfo();
    } else {
      account.value = null;
    }
  }
}
