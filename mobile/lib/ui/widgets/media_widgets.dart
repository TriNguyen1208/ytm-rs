import 'dart:io' show Platform;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:ytm_mobile/services/app_state.dart';
import 'package:ytm_mobile/src/rust/api.dart';
import 'package:ytm_mobile/ui/screens/artist_screen.dart';
import 'package:ytm_mobile/ui/screens/collection_screen.dart';
import 'package:ytm_mobile/ui/theme.dart';

class ArtworkImage extends StatelessWidget {
  final List<ThumbDto> thumbs;
  final double size;
  final double radius;
  final bool round;
  final int minPx;

  const ArtworkImage({
    super.key,
    required this.thumbs,
    this.size = 52,
    this.radius = 8,
    this.round = false,
    this.minPx = 300,
  });

  @override
  Widget build(BuildContext context) {
    final url = bestThumbUrl(thumbs, minPx: minPx);
    final placeholder = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: YtmTheme.surfaceHigh,
        shape: round ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: round ? null : BorderRadius.circular(radius),
      ),
      child: Icon(
        round ? Icons.person_rounded : Icons.music_note_rounded,
        color: YtmTheme.textSecondary,
        size: size * 0.45,
      ),
    );
    if (url == null || url.isEmpty) return placeholder;

    final img = CachedNetworkImage(
      imageUrl: url,
      width: size,
      height: size,
      fit: BoxFit.cover,
      placeholder: (_, __) => placeholder,
      errorWidget: (_, __, ___) => placeholder,
    );
    if (round) {
      return ClipOval(child: img);
    }
    return ClipRRect(borderRadius: BorderRadius.circular(radius), child: img);
  }
}

void navigateToTarget(
  BuildContext context,
  TargetDto target, {
  List<TrackDto>? queue,
  bool useActiveTabNavigator = false,
}) {
  final services = AppServices.of(context);
  NavigatorState? targetNav;
  if (useActiveTabNavigator) {
    targetNav = services.activeTabNavigator?.call()?.currentState;
  }
  targetNav ??= Navigator.of(context);

  switch (target) {
    case TargetDto_Song(:final track):
      services.audio.playTrack(track, contextQueue: queue);
    case TargetDto_Album(:final id):
      targetNav.push(
        MaterialPageRoute(builder: (_) => CollectionScreen(id: id, isAlbum: true)),
      );
    case TargetDto_Playlist(:final id):
      targetNav.push(
        MaterialPageRoute(builder: (_) => CollectionScreen(id: id, isAlbum: false)),
      );
    case TargetDto_Artist(:final id):
      targetNav.push(
        MaterialPageRoute(builder: (_) => ArtistScreen(artistId: id)),
      );
  }
}

class CardTile extends StatelessWidget {
  final CardDto card;
  final double width;

  const CardTile({super.key, required this.card, this.width = 148});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => navigateToTarget(context, card.target),
        child: Column(
          crossAxisAlignment: card.round ? CrossAxisAlignment.center : CrossAxisAlignment.start,
          children: [
            ArtworkImage(
              thumbs: card.thumbs,
              size: width,
              radius: 10,
              round: card.round,
              minPx: 360,
            ),
            const SizedBox(height: 8),
            Text(
              card.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: card.round ? TextAlign.center : TextAlign.start,
              style: const TextStyle(
                color: YtmTheme.textPrimary,
                fontWeight: FontWeight.w600,
                fontSize: 13.5,
                height: 1.2,
              ),
            ),
            if (card.subtitle.isNotEmpty) ...[
              const SizedBox(height: 3),
              Text(
                card.subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: card.round ? TextAlign.center : TextAlign.start,
                style: const TextStyle(color: YtmTheme.textSecondary, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class TrackTile extends StatelessWidget {
  final TrackDto track;
  final VoidCallback? onTap;
  final int? trackNumber;
  final bool showArtwork;
  final Widget? trailing;

  const TrackTile({
    super.key,
    required this.track,
    this.onTap,
    this.trackNumber,
    this.showArtwork = true,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final services = AppServices.of(context);
    return ValueListenableBuilder<TrackDto?>(
      valueListenable: services.audio.currentTrack,
      builder: (context, activeTrack, _) {
        final isPlaying = activeTrack?.id == track.id;
        final artists = track.artists.map((a) => a.name).join(', ');
        final duration = formatDuration(track.durationSecs);
        final subtitle = [
          if (artists.isNotEmpty) artists,
          if (duration.isNotEmpty) duration,
        ].join(' • ');

        return ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
          leading: showArtwork
              ? Stack(
                  alignment: Alignment.center,
                  children: [
                    ArtworkImage(thumbs: track.thumbs, size: 50, radius: 7, minPx: 180),
                    if (isPlaying)
                      Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: const Icon(Icons.equalizer_rounded, color: YtmTheme.accent, size: 22),
                      ),
                  ],
                )
              : SizedBox(
                  width: 32,
                  child: Center(
                    child: isPlaying
                        ? const Icon(Icons.equalizer_rounded, color: YtmTheme.accent, size: 20)
                        : Text(
                            trackNumber?.toString() ?? '•',
                            style: const TextStyle(color: YtmTheme.textSecondary, fontSize: 14),
                          ),
                  ),
                ),
          title: Row(
            children: [
              Expanded(
                child: Text(
                  track.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isPlaying ? YtmTheme.accent : YtmTheme.textPrimary,
                    fontWeight: isPlaying ? FontWeight.w700 : FontWeight.w500,
                    fontSize: 15,
                  ),
                ),
              ),
              if (track.explicit)
                Container(
                  margin: const EdgeInsets.only(left: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                  decoration: BoxDecoration(
                    color: YtmTheme.surfaceHigh,
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: const Text('E', style: TextStyle(fontSize: 10, color: YtmTheme.textSecondary)),
                ),
            ],
          ),
          subtitle: subtitle.isNotEmpty
              ? Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: YtmTheme.textSecondary, fontSize: 13),
                )
              : null,
          trailing: trailing ??
              IconButton(
                icon: const Icon(Icons.more_vert_rounded, color: YtmTheme.textSecondary, size: 20),
                onPressed: () => showTrackMenu(context, track),
              ),
          onTap: onTap ?? () => services.audio.playTrack(track),
        );
      },
    );
  }
}

void showTrackMenu(
  BuildContext context,
  TrackDto track, {
  bool closeParentModal = false,
}) {
  final services = AppServices.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final rootNav = Navigator.of(context, rootNavigator: true);
  final firstArtistId = track.artists.where((a) => a.id != null).map((a) => a.id!).firstOrNull;
  final albumId = track.album?.id;

  showModalBottomSheet(
    context: context,
    useRootNavigator: true,
    backgroundColor: YtmTheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (ctx) {
      return SafeArea(
        child: ValueListenableBuilder<Set<String>>(
          valueListenable: services.downloadedIds,
          builder: (_, downloaded, __) {
            final isDownloaded = downloaded.contains(track.id);
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: ArtworkImage(thumbs: track.thumbs, size: 46, radius: 6),
                  title: Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(
                    track.artists.map((a) => a.name).join(', '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: YtmTheme.textSecondary),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.playlist_play_rounded),
                  title: const Text('Play next'),
                  onTap: () {
                    Navigator.pop(ctx);
                    services.audio.playNext(track);
                    messenger.showSnackBar(const SnackBar(content: Text('Playing next')));
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.queue_music_rounded),
                  title: const Text('Add to queue'),
                  onTap: () {
                    Navigator.pop(ctx);
                    services.audio.addToQueue(track);
                    messenger.showSnackBar(const SnackBar(content: Text('Added to queue')));
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.playlist_add_rounded),
                  title: const Text('Save to playlist'),
                  onTap: () {
                    Navigator.pop(ctx);
                    showAddToPlaylistSheet(context, track);
                  },
                ),
                ListTile(
                  leading: Icon(isDownloaded ? Icons.delete_outline_rounded : Icons.download_rounded),
                  title: Text(isDownloaded ? 'Remove offline download' : 'Download offline'),
                  onTap: () async {
                    Navigator.pop(ctx);
                    try {
                      if (isDownloaded) {
                        await deleteDownloadedTrack(videoId: track.id);
                        messenger.showSnackBar(const SnackBar(content: Text('Removed download')));
                      } else {
                        messenger.showSnackBar(SnackBar(content: Text('Downloading ${track.title}...')));
                        final preferOpus = !kIsWeb && Platform.isAndroid;
                        await downloadTrack(track: track, preferOpus: preferOpus);
                        messenger.showSnackBar(SnackBar(content: Text('Downloaded ${track.title}')));
                      }
                      await services.refreshDownloads();
                    } catch (e) {
                      messenger.showSnackBar(SnackBar(content: Text('Download failed: $e')));
                    }
                  },
                ),
                if (firstArtistId != null)
                  ListTile(
                    leading: const Icon(Icons.person_outline_rounded),
                    title: const Text('Go to artist'),
                    onTap: () {
                      Navigator.pop(ctx);
                      if (closeParentModal && rootNav.canPop()) {
                        rootNav.pop();
                      }
                      navigateToTarget(
                        context,
                        TargetDto.artist(id: firstArtistId),
                        useActiveTabNavigator: closeParentModal,
                      );
                    },
                  ),
                if (albumId != null)
                  ListTile(
                    leading: const Icon(Icons.album_outlined),
                    title: const Text('Go to album'),
                    onTap: () {
                      Navigator.pop(ctx);
                      if (closeParentModal && rootNav.canPop()) {
                        rootNav.pop();
                      }
                      navigateToTarget(
                        context,
                        TargetDto.album(id: albumId),
                        useActiveTabNavigator: closeParentModal,
                      );
                    },
                  ),
              ],
            );
          },
        ),
      );
    },
  );
}

Future<void> showAddToPlaylistSheet(BuildContext context, TrackDto track) async {
  final services = AppServices.of(context);
  final messenger = ScaffoldMessenger.of(context);
  if (services.auth.account.value == null) {
    messenger.showSnackBar(
      const SnackBar(content: Text('Please sign in with Google to save to a playlist.')),
    );
    return;
  }

  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: YtmTheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (ctx) => _AddToPlaylistSheet(track: track, messenger: messenger),
  );
}

class _AddToPlaylistSheet extends StatefulWidget {
  final TrackDto track;
  final ScaffoldMessengerState messenger;

  const _AddToPlaylistSheet({required this.track, required this.messenger});

  @override
  State<_AddToPlaylistSheet> createState() => _AddToPlaylistSheetState();
}

class _AddToPlaylistSheetState extends State<_AddToPlaylistSheet> {
  List<CardDto> _playlists = [];
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final lib = await getLibrary();
      if (mounted) {
        setState(() {
          _playlists = lib.playlists;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  Future<void> _createNew() async {
    final controller = TextEditingController();
    final title = await showDialog<String>(
      context: context,
      builder: (dCtx) => AlertDialog(
        backgroundColor: YtmTheme.surfaceHigh,
        title: const Text('New playlist'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Playlist title'),
          onSubmitted: (v) => Navigator.pop(dCtx, v.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dCtx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dCtx, controller.text.trim()),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (title == null || title.isEmpty || !mounted) return;

    setState(() => _busy = true);
    try {
      await createPlaylist(title: title, videoId: widget.track.id);
      if (mounted) {
        AppServices.of(context).notifyLibraryChanged();
        Navigator.pop(context);
        widget.messenger.showSnackBar(
          SnackBar(content: Text('Created "$title" and added ${widget.track.title}')),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        widget.messenger.showSnackBar(SnackBar(content: Text('Failed: $e')));
      }
    }
  }

  Future<void> _addTo(CardDto card) async {
    final pid = switch (card.target) {
      TargetDto_Playlist(:final id) => id,
      _ => null,
    };
    if (pid == null || _busy) return;
    setState(() => _busy = true);
    try {
      await addToPlaylist(playlistId: pid, videoIds: [widget.track.id]);
      if (mounted) {
        AppServices.of(context).notifyLibraryChanged();
        Navigator.pop(context);
        widget.messenger.showSnackBar(
          SnackBar(content: Text('Added to ${card.title}')),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        widget.messenger.showSnackBar(SnackBar(content: Text('Failed: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.65,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: const Text(
                'Save to playlist',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
              ),
              trailing: TextButton.icon(
                icon: const Icon(Icons.add_rounded),
                label: const Text('New'),
                onPressed: _busy ? null : _createNew,
              ),
            ),
            const Divider(height: 1),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(28),
                child: CircularProgressIndicator(),
              )
            else if (_error != null)
              Padding(
                padding: const EdgeInsets.all(20),
                child: Text(_error!, style: const TextStyle(color: YtmTheme.textSecondary)),
              )
            else if (_playlists.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No playlists yet. Tap "New" to create one.',
                  style: TextStyle(color: YtmTheme.textSecondary),
                ),
              )
            else
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: _playlists.length,
                  itemBuilder: (_, i) {
                    final p = _playlists[i];
                    return ListTile(
                      enabled: !_busy,
                      leading: ArtworkImage(thumbs: p.thumbs, size: 46, radius: 6),
                      title: Text(p.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: p.subtitle.isNotEmpty
                          ? Text(
                              p.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: YtmTheme.textSecondary),
                            )
                          : null,
                      onTap: () => _addTo(p),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
