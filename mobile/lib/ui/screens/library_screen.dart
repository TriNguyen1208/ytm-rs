import 'package:flutter/material.dart';
import 'package:ytm_mobile/services/app_state.dart';
import 'package:ytm_mobile/src/rust/api.dart';
import 'package:ytm_mobile/ui/screens/login_webview_screen.dart';
import 'package:ytm_mobile/ui/theme.dart';
import 'package:ytm_mobile/ui/widgets/media_widgets.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  AppServices? _services;
  LibraryDto? _lib;
  List<TrackDto> _history = [];
  List<DownloadedTrackDto> _downloads = [];
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 4, vsync: this);
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final services = AppServices.of(context);
    if (_services != services) {
      _detachListeners();
      _services = services;
      services.libraryVersion.addListener(_load);
      services.downloadedIds.addListener(_reloadDownloadsOnly);
    }
  }

  void _detachListeners() {
    _services?.libraryVersion.removeListener(_load);
    _services?.downloadedIds.removeListener(_reloadDownloadsOnly);
  }

  @override
  void dispose() {
    _detachListeners();
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _reloadDownloadsOnly() async {
    try {
      final downloads = await getDownloadedTracks();
      if (mounted) {
        setState(() => _downloads = downloads);
      }
    } catch (_) {}
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() => _loading = true);
    try {
      final downloads = await getDownloadedTracks();
      LibraryDto? lib;
      List<TrackDto> history = [];
      if (await isLoggedIn()) {
        lib = await getLibrary();
        history = await getHistory().catchError((_) => <TrackDto>[]);
      }
      if (mounted) {
        setState(() {
          _downloads = downloads;
          _lib = lib;
          _history = history;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = AppServices.of(context).auth;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Library', style: TextStyle(fontWeight: FontWeight.w700)),
        actions: [
          IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: _load),
        ],
        bottom: TabBar(
          controller: _tabs,
          indicatorColor: YtmTheme.accent,
          labelColor: YtmTheme.textPrimary,
          unselectedLabelColor: YtmTheme.textSecondary,
          tabs: const [
            Tab(text: 'Downloads'),
            Tab(text: 'Playlists'),
            Tab(text: 'Albums & Artists'),
            Tab(text: 'History'),
          ],
        ),
      ),
      body: ValueListenableBuilder<AccountInfoDto?>(
        valueListenable: auth.account,
        builder: (_, account, __) {
          return TabBarView(
            controller: _tabs,
            children: [
              _buildDownloads(),
              account == null ? _signInPrompt(context) : _buildCards(_lib?.playlists ?? []),
              account == null ? _signInPrompt(context) : _buildAlbumsAndArtists(),
              account == null ? _signInPrompt(context) : _buildTracks(_history),
            ],
          );
        },
      ),
    );
  }

  Widget _signInPrompt(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.library_music_outlined, size: 52, color: YtmTheme.textSecondary),
            const SizedBox(height: 14),
            const Text(
              'Sign in with Google to access your YouTube Music playlists, albums, and history.',
              textAlign: TextAlign.center,
              style: TextStyle(color: YtmTheme.textSecondary, fontSize: 15),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              icon: const Icon(Icons.login_rounded),
              label: const Text('Sign in with Google'),
              onPressed: () async {
                final ok = await Navigator.of(context, rootNavigator: true).push<bool>(
                  MaterialPageRoute(builder: (_) => const LoginWebViewScreen()),
                );
                if (ok == true) _load();
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDownloads() {
    if (_loading && _downloads.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_downloads.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'No offline downloads yet.\nTap the download icon on any track or album to save it for offline playback.',
            textAlign: TextAlign.center,
            style: TextStyle(color: YtmTheme.textSecondary),
          ),
        ),
      );
    }
    final tracks = _downloads.map((d) => d.track).toList();
    final audio = AppServices.of(context).audio;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.only(bottom: 110),
        itemCount: _downloads.length + 1,
        itemBuilder: (_, i) {
          if (i == 0) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  FilledButton.icon(
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('Play all'),
                    onPressed: () => audio.playTracks(tracks),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.shuffle_rounded),
                    label: const Text('Shuffle'),
                    onPressed: () => audio.playTracks(tracks, shuffle: true),
                  ),
                ],
              ),
            );
          }
          final idx = i - 1;
          final item = _downloads[idx];
          return TrackTile(
            track: item.track,
            onTap: () => audio.playTracks(tracks, startIndex: idx),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline_rounded, color: YtmTheme.textSecondary),
              onPressed: () async {
                final services = AppServices.of(context);
                await deleteDownloadedTrack(videoId: item.track.id);
                await services.refreshDownloads();
                _load();
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildAlbumsAndArtists() {
    final albums = _lib?.albums ?? [];
    final artists = _lib?.artists ?? [];
    final podcasts = _lib?.podcasts ?? [];
    if (_loading && albums.isEmpty && artists.isEmpty && podcasts.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (albums.isEmpty && artists.isEmpty && podcasts.isEmpty) {
      return const Center(
        child: Text('Nothing here yet', style: TextStyle(color: YtmTheme.textSecondary)),
      );
    }
    Widget sectionHeader(String title) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
          child: Text(
            title,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
        );
    Widget cardRow(CardDto card) => ListTile(
          leading: ArtworkImage(thumbs: card.thumbs, size: 52, radius: 8, round: card.round),
          title: Text(card.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: card.subtitle.isNotEmpty
              ? Text(
                  card.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: YtmTheme.textSecondary),
                )
              : null,
          onTap: () => navigateToTarget(context, card.target),
        );

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 110),
        children: [
          if (albums.isNotEmpty) ...[
            sectionHeader('Albums'),
            ...albums.map(cardRow),
          ],
          if (artists.isNotEmpty) ...[
            sectionHeader('Artists'),
            ...artists.map(cardRow),
          ],
          if (podcasts.isNotEmpty) ...[
            sectionHeader('Podcasts'),
            ...podcasts.map(cardRow),
          ],
        ],
      ),
    );
  }

  Widget _buildCards(List<CardDto> cards) {
    if (_loading && cards.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (cards.isEmpty) {
      return const Center(child: Text('Nothing here yet', style: TextStyle(color: YtmTheme.textSecondary)));
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.only(bottom: 110),
        itemCount: cards.length,
        itemBuilder: (_, i) {
          final card = cards[i];
          return ListTile(
            leading: ArtworkImage(thumbs: card.thumbs, size: 52, radius: 8, round: card.round),
            title: Text(card.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: card.subtitle.isNotEmpty
                ? Text(card.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: YtmTheme.textSecondary))
                : null,
            onTap: () => navigateToTarget(context, card.target),
          );
        },
      ),
    );
  }

  Widget _buildTracks(List<TrackDto> tracks) {
    if (_loading && tracks.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (tracks.isEmpty) {
      return const Center(child: Text('No history yet', style: TextStyle(color: YtmTheme.textSecondary)));
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.only(bottom: 110),
        itemCount: tracks.length,
        itemBuilder: (_, i) => TrackTile(
          track: tracks[i],
          onTap: () => AppServices.of(context).audio.playTracks(tracks, startIndex: i),
        ),
      ),
    );
  }
}
