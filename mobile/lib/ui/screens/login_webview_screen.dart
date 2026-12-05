import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:ytm_mobile/services/app_state.dart';
import 'package:ytm_mobile/services/cookie_channel.dart';

class LoginWebViewScreen extends StatefulWidget {
  const LoginWebViewScreen({super.key});

  @override
  State<LoginWebViewScreen> createState() => _LoginWebViewScreenState();
}

class _LoginWebViewScreenState extends State<LoginWebViewScreen> {
  static const _loginUrl =
      'https://accounts.google.com/ServiceLogin?service=youtube&continue=https%3A%2F%2Fmusic.youtube.com%2F';
  static const _iosSafariUa =
      'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) '
      'AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1';

  late final WebViewController _controller;
  bool _capturing = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (mounted) setState(() => _loading = true);
          },
          onPageFinished: (url) async {
            if (mounted) setState(() => _loading = false);
            final uri = Uri.tryParse(url);
            final host = uri?.host.toLowerCase() ?? '';
            if (host == 'music.youtube.com' ||
                host == 'www.youtube.com' ||
                host == 'm.youtube.com') {
              await _tryCaptureCookies(userInitiated: false);
            }
          },
        ),
      );
    if (!kIsWeb && Platform.isIOS) {
      _controller.setUserAgent(_iosSafariUa);
    }
    _controller.loadRequest(Uri.parse(_loginUrl));
  }

  static bool _hasYoutubeSessionCookies(String cookieHeader) {
    if (cookieHeader.isEmpty) return false;
    final hasApiSid = cookieHeader.contains('SAPISID=') ||
        cookieHeader.contains('__Secure-3PAPISID=');
    final hasHttpOnlySid = cookieHeader.contains('__Secure-3PSID=') ||
        cookieHeader.contains('__Secure-1PSID=') ||
        cookieHeader.contains('HSID=') ||
        cookieHeader.contains('SID=');
    return hasApiSid && hasHttpOnlySid;
  }

  static String _formatError(Object e) {
    if (e is AnyhowException) {
      return e.message;
    }
    return e.toString();
  }

  Future<void> _tryCaptureCookies({required bool userInitiated}) async {
    if (_capturing) return;
    _capturing = true;
    try {
      String cookieHeader = '';
      // On iOS WKWebView, WKHTTPCookieStore can lag briefly behind onPageFinished
      // while the WebKit network process flushes Set-Cookie headers.
      final maxAttempts = userInitiated ? 3 : 6;
      for (var attempt = 0; attempt < maxAttempts; attempt++) {
        cookieHeader = await CookieChannel.getYoutubeCookies();
        if (_hasYoutubeSessionCookies(cookieHeader)) {
          break;
        }
        await Future<void>.delayed(const Duration(milliseconds: 400));
        if (!mounted) {
          _capturing = false;
          return;
        }
      }

      if (!_hasYoutubeSessionCookies(cookieHeader)) {
        _capturing = false;
        if (userInitiated && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'No YouTube Music session cookies yet. Please complete Google sign-in and wait for music.youtube.com to load.',
              ),
            ),
          );
        }
        return;
      }

      if (!mounted) return;
      await AppServices.of(context).auth.signInWithCookies(cookieHeader);
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      _capturing = false;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 6),
            content: Text('Sign-in failed: ${_formatError(e)}'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sign in with Google'),
        actions: [
          TextButton(
            onPressed: () => _tryCaptureCookies(userInitiated: true),
            child: const Text('Done'),
          ),
        ],
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (_loading) const LinearProgressIndicator(minHeight: 2),
        ],
      ),
    );
  }
}
