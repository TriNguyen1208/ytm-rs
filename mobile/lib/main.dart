import 'dart:async';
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
  try {
    await RustLib.init(
      externalLibrary: (!kIsWeb && Platform.isIOS)
          ? ExternalLibrary.process(iKnowHowToUseIt: true)
          : null,
    );

    final supportDir = await getApplicationSupportDirectory();
    final localeTag =
        WidgetsBinding.instance.platformDispatcher.locale.toLanguageTag();
    await initApp(dataDir: supportDir.path, language: localeTag);

    final auth = AuthService();

    YtmAudioHandler audioHandler;
    try {
      audioHandler = await AudioService.init(
        builder: () => YtmAudioHandler(),
        config: const AudioServiceConfig(
          androidNotificationChannelId:
              'io.github.grapedjuice.ytmrs.channel.audio',
          androidNotificationChannelName: 'YT Music Playback',
          androidNotificationOngoing: true,
          androidStopForegroundOnPause: true,
        ),
      );
    } catch (e) {
      debugPrint('AudioService.init warning: $e');
      audioHandler = YtmAudioHandler();
    }

    final downloadedIds = ValueNotifier<Set<String>>({});

    runApp(
      AppServices(
        auth: auth,
        audio: audioHandler,
        downloadedIds: downloadedIds,
        child: const YtmMobileApp(),
      ),
    );

    // Hydrate account metadata and local downloads after the first frame so
    // cold launch on iOS renders immediately without waiting on network I/O.
    unawaited(auth.restoreSession());
    unawaited(
      getDownloadedTracks().then((downloaded) {
        downloadedIds.value = downloaded.map((d) => d.track.id).toSet();
      }).catchError((_) {}),
    );
  } catch (e, st) {
    debugPrint('Fatal startup error: $e\n$st');
    runApp(_StartupErrorApp(error: e, stackTrace: st));
  }
}

class _StartupErrorApp extends StatelessWidget {
  final Object error;
  final StackTrace stackTrace;

  const _StartupErrorApp({required this.error, required this.stackTrace});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'YT Music',
      debugShowCheckedModeBanner: false,
      theme: YtmTheme.dark(),
      home: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Failed to start YT Music',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: YtmTheme.accent,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SelectableText(
                    '$error\n\n$stackTrace',
                    style: const TextStyle(
                      fontSize: 12,
                      color: YtmTheme.textSecondary,
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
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
