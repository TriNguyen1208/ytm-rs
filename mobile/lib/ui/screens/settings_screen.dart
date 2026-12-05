import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:ytm_mobile/services/app_state.dart';
import 'package:ytm_mobile/src/rust/api.dart';
import 'package:ytm_mobile/ui/screens/login_webview_screen.dart';
import 'package:ytm_mobile/ui/theme.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  BigInt _cacheBytes = BigInt.zero;
  List<ChannelInfoDto> _channels = [];

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final size = await getCacheSizeBytes();
    List<ChannelInfoDto> channels = [];
    if (await isLoggedIn()) {
      channels = await getChannels().catchError((_) => <ChannelInfoDto>[]);
    }
    if (mounted) {
      setState(() {
        _cacheBytes = size;
        _channels = channels;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final services = AppServices.of(context);
    final auth = services.auth;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ValueListenableBuilder<AccountInfoDto?>(
        valueListenable: auth.account,
        builder: (_, account, __) {
          return ListView(
            padding: const EdgeInsets.only(bottom: 110),
            children: [
              if (account == null)
                ListTile(
                  leading: const Icon(Icons.login_rounded, color: YtmTheme.accent),
                  title: const Text('Sign in with Google'),
                  subtitle: const Text('Access playlists, Liked Music, history, and Premium audio'),
                  onTap: () async {
                    final ok = await Navigator.of(context, rootNavigator: true).push<bool>(
                      MaterialPageRoute(builder: (_) => const LoginWebViewScreen()),
                    );
                    if (ok == true) _refresh();
                  },
                )
              else ...[
                ListTile(
                  leading: account.avatarUrl != null
                      ? CircleAvatar(backgroundImage: NetworkImage(account.avatarUrl!))
                      : const CircleAvatar(child: Icon(Icons.person_rounded)),
                  title: Text(account.name ?? 'Google Account'),
                  subtitle: Text(account.isPremium ? 'YouTube Music Premium' : 'Signed in'),
                  trailing: TextButton(
                    onPressed: () async {
                      await auth.signOut();
                      _refresh();
                    },
                    child: const Text('Sign out'),
                  ),
                ),
                if (_channels.length > 1)
                  ExpansionTile(
                    leading: const Icon(Icons.switch_account_outlined),
                    title: const Text('Switch channel'),
                    children: _channels
                        .map(
                          (ch) => ListTile(
                            title: Text(ch.name),
                            subtitle: ch.handle != null ? Text(ch.handle!) : null,
                            trailing: ch.active ? const Icon(Icons.check_rounded, color: YtmTheme.accent) : null,
                            onTap: () async {
                              await switchChannel(pageId: ch.pageId);
                              await auth.refreshAccount();
                              await services.refreshSavedCollections();
                              services.notifyLibraryChanged();
                              await _refresh();
                            },
                          ),
                        )
                        .toList(),
                  ),
              ],
              const Divider(),
              ValueListenableBuilder<bool>(
                valueListenable: services.restrictedMode,
                builder: (_, restricted, __) => SwitchListTile(
                  secondary: const Icon(Icons.shield_outlined),
                  title: const Text('Restricted Mode'),
                  subtitle: const Text('Hide songs marked explicit or mature'),
                  value: restricted,
                  onChanged: (val) async {
                    services.restrictedMode.value = val;
                    await setRestrictedMode(enabled: val);
                  },
                ),
              ),
              ListTile(
                leading: const Icon(Icons.cleaning_services_outlined),
                title: const Text('Clear cache'),
                subtitle: Text('Currently using ${(_cacheBytes.toDouble() / (1024 * 1024)).toStringAsFixed(1)} MB'),
                onTap: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  final freed = await clearCache();
                  if (mounted) {
                    messenger.showSnackBar(
                      SnackBar(content: Text('Freed ${(freed.toDouble() / (1024 * 1024)).toStringAsFixed(1)} MB')),
                    );
                    _refresh();
                  }
                },
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.info_outline_rounded),
                title: const Text('ytm-rs Mobile'),
                subtitle: Text(
                  !kIsWeb && Platform.isIOS
                      ? 'Built for iOS sideloading (7-day refresh via SideStore/AltStore keeps all data & login).'
                      : 'Powered by ytm-core (Rust) + Flutter.',
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
