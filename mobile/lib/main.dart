import 'dart:io' show Platform;

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart';
import 'package:path_provider/path_provider.dart';
import 'package:ytm_mobile/services/app_state.dart';
import 'package:ytm_mobile/services/audio_handler.dart';
import 'package:ytm_mobile/services/auth_service.dart';
import 'package:ytm_mobile/src/rust/api.dart';
import 'package:ytm_mobile/src/rust/frb_generated.dart';
import 'package:ytm_mobile/ui/screens/home_screen.dart';
import 'package:ytm_mobile/ui/screens/library_screen.dart';
import 'package:ytm_mobile/ui/screens/search_screen.dart';
import 'package:ytm_mobile/ui/theme.dart';
import 'package:ytm_mobile/ui/widgets/mini_player.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await RustLib.init(
    externalLibrary: (!kIsWeb && Platform.isIOS)
        ? ExternalLibrary.process(iKnowHowToUseIt: true)
        : null,
  );

  final supportDir = await getApplicationSupportDirectory();
  final localeTag = WidgetsBinding.instance.platformDispatcher.locale.toLanguageTag();
  await initApp(dataDir: supportDir.path, language: localeTag);

  final auth = AuthService();
  await auth.restoreSession();

  final audioHandler = await AudioService.init(
    builder: () => YtmAudioHandler(),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'io.github.grapedjuice.ytmrs.channel.audio',
      androidNotificationChannelName: 'YT Music Playback',
      androidNotificationOngoing: true,
      androidStopForegroundOnPause: true,
    ),
  );

  final downloadedIds = ValueNotifier<Set<String>>({});
  try {
    final downloaded = await getDownloadedTracks();
    downloadedIds.value = downloaded.map((d) => d.track.id).toSet();
  } catch (_) {}

  runApp(
    AppServices(
      auth: auth,
      audio: audioHandler,
      downloadedIds: downloadedIds,
      child: const YtmMobileApp(),
    ),
  );
}

class YtmMobileApp extends StatelessWidget {
  const YtmMobileApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'YT Music',
      debugShowCheckedModeBanner: false,
      theme: YtmTheme.dark(),
      home: const MobileShell(),
    );
  }
}

class MobileShell extends StatefulWidget {
  const MobileShell({super.key});

  @override
  State<MobileShell> createState() => _MobileShellState();
}

class _MobileShellState extends State<MobileShell> {
  int _tab = 0;

  static const _pages = [
    HomeScreen(),
    SearchScreen(),
    LibraryScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _tab, children: _pages),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const MiniPlayer(),
          NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (i) => setState(() => _tab = i),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home_rounded),
                label: 'Home',
              ),
              NavigationDestination(
                icon: Icon(Icons.search_rounded),
                selectedIcon: Icon(Icons.search_rounded),
                label: 'Search',
              ),
              NavigationDestination(
                icon: Icon(Icons.library_music_outlined),
                selectedIcon: Icon(Icons.library_music_rounded),
                label: 'Library',
              ),
            ],
          ),
        ],
      ),
    );
  }
}
