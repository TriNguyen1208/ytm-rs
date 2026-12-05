import 'package:flutter/material.dart';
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
            if (url.startsWith('https://music.youtube.com')) {
              await _tryCaptureCookies();
            }
          },
        ),
      )
      ..loadRequest(Uri.parse(_loginUrl));
  }

  Future<void> _tryCaptureCookies() async {
    if (_capturing) return;
    _capturing = true;
    try {
      String cookieHeader = await CookieChannel.getYoutubeCookies();
      if (cookieHeader.isEmpty) {
        final raw = await _controller.runJavaScriptReturningResult('document.cookie');
        cookieHeader = raw.toString().replaceAll(RegExp(r'^"|"$'), '');
      }
      if (!cookieHeader.contains('SAPISID=')) {
        _capturing = false;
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
          SnackBar(content: Text('Sign-in failed: $e')),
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
            onPressed: _tryCaptureCookies,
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
