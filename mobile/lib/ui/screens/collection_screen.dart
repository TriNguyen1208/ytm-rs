import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:ytm_mobile/services/app_state.dart';
import 'package:ytm_mobile/src/rust/api.dart';
import 'package:ytm_mobile/ui/theme.dart';
import 'package:ytm_mobile/ui/widgets/media_widgets.dart';

class CollectionScreen extends StatefulWidget {
  final String id;
  final bool isAlbum;

  const CollectionScreen({super.key, required this.id, required this.isAlbum});

  @override
  State<CollectionScreen> createState() => _CollectionScreenState();
}

class _CollectionScreenState extends State<CollectionScreen> {
  CollectionDto? _data;
  bool _loading = true;
  bool _saving = false;
  bool _downloadingAll = false;
  int _downloadDone = 0;
  int _downloadTotal = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final col = widget.isAlbum
          ? await getAlbum(id: widget.id)
          : await getPlaylist(id: widget.id);
      if (mounted) {
        setState(() {
          _data = col;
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

  Future<void> _toggleSave(CollectionDto col) async {
    if (_saving) return;
    final services = AppServices.of(context);
    final messenger = ScaffoldMessenger.of(context);
    if (services.auth.account.value == null) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Please sign in with Google to save to your library.'),
        ),
      );
      return;
    }
    final targetId = (col.saveId != null && col.saveId!.isNotEmpty)
        ? col.saveId!
        : col.id;
    final currentlySaved = services.isCollectionSaved(col);
    final nextSaved = !currentlySaved;

    setState(() => _saving = true);
    try {
      await saveCollection(playlistId: targetId, save: nextSaved);
      services.markCollectionSaved(col, nextSaved);
      if (mounted) {
        final kind = col.isAlbum ? 'album' : 'playlist';
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              nextSaved
                  ? 'Saved $kind to library'
                  : 'Removed $kind from library',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text('Failed to update library: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _downloadAll(CollectionDto col) async {
    if (_downloadingAll) return;
    setState(() {
      _downloadingAll = true;
      _downloadDone = 0;
      _downloadTotal = col.tracks.length;
    });
    final services = AppServices.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final preferOpus = !kIsWeb && Platform.isAndroid;
    int ok = 0;
    String? lastError;
    try {
      for (final track in col.tracks) {
        if (services.downloadedIds.value.contains(track.id)) {
          ok++;
          if (mounted) setState(() => _downloadDone = ok);
          continue;
        }
        try {
          await downloadTrack(track: track, preferOpus: preferOpus);
          ok++;
          await services.refreshDownloads();
          if (mounted) setState(() => _downloadDone = ok);
        } catch (e) {
          lastError = e.toString();
        }
      }
      if (mounted) {
        final msg = lastError != null && ok < col.tracks.length
            ? 'Downloaded $ok/${col.tracks.length} tracks ($lastError)'
            : 'Downloaded $ok of ${col.tracks.length} tracks';
        messenger.showSnackBar(SnackBar(content: Text(msg)));
      }
    } finally {
      if (mounted) setState(() => _downloadingAll = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final services = AppServices.of(context);
    final audio = services.audio;
    final col = _data;

    return Scaffold(
      appBar: AppBar(title: Text(col?.title ?? '')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null || col == null
              ? Center(child: Text(_error ?? 'Failed to load'))
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 110),
                  itemCount: col.tracks.length + 1,
                  itemBuilder: (_, i) {
                    if (i == 0) {
                      final canSave = !col.owned &&
                          ((col.saveId != null && col.saveId!.isNotEmpty) ||
                              !col.isAlbum);
                      return Padding(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
                        child: Column(
                          children: [
                            ArtworkImage(thumbs: col.thumbs, size: 196, radius: 14, minPx: 544),
                            const SizedBox(height: 16),
                            Text(
                              col.title,
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                            ),
                            if (col.subtitle.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                col.subtitle,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: YtmTheme.textSecondary, fontSize: 14),
                              ),
                            ],
                            if (col.description != null && col.description!.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                col.description!,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: YtmTheme.textSecondary, fontSize: 12.5),
                              ),
                            ],
                            const SizedBox(height: 18),
                            Wrap(
                              alignment: WrapAlignment.center,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 10,
                              runSpacing: 10,
                              children: [
                                FilledButton.icon(
                                  icon: const Icon(Icons.play_arrow_rounded),
                                  label: const Text('Play'),
                                  onPressed: col.tracks.isEmpty
                                      ? null
                                      : () => audio.playTracks(col.tracks),
                                ),
                                OutlinedButton.icon(
                                  icon: const Icon(Icons.shuffle_rounded),
                                  label: const Text('Shuffle'),
                                  onPressed: col.tracks.isEmpty
                                      ? null
                                      : () => audio.playTracks(col.tracks, shuffle: true),
                                ),
                                if (canSave)
                                  ValueListenableBuilder<Set<String>>(
                                    valueListenable: services.savedCollectionIds,
                                    builder: (_, __, ___) {
                                      final isSaved = services.isCollectionSaved(col);
                                      return OutlinedButton.icon(
                                        icon: _saving
                                            ? const SizedBox(
                                                width: 16,
                                                height: 16,
                                                child: CircularProgressIndicator(strokeWidth: 2),
                                              )
                                            : Icon(
                                                isSaved
                                                    ? Icons.library_add_check_rounded
                                                    : Icons.library_add_outlined,
                                                color: isSaved ? YtmTheme.accent : null,
                                              ),
                                        label: Text(isSaved ? 'Saved' : 'Save'),
                                        onPressed: _saving ? null : () => _toggleSave(col),
                                      );
                                    },
                                  ),
                                IconButton(
                                  tooltip: _downloadingAll
                                      ? 'Downloading $_downloadDone/$_downloadTotal'
                                      : 'Download all',
                                  icon: _downloadingAll
                                      ? Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const SizedBox(
                                              width: 18,
                                              height: 18,
                                              child: CircularProgressIndicator(strokeWidth: 2),
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              '$_downloadDone/$_downloadTotal',
                                              style: const TextStyle(fontSize: 12),
                                            ),
                                          ],
                                        )
                                      : const Icon(Icons.download_for_offline_outlined),
                                  onPressed: col.tracks.isEmpty ? null : () => _downloadAll(col),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    }
                    final track = col.tracks[i - 1];
                    return TrackTile(
                      track: track,
                      showArtwork: !col.isAlbum,
                      trackNumber: track.trackNr ?? i,
                      onTap: () => audio.playTracks(col.tracks, startIndex: i - 1),
                    );
                  },
                ),
    );
  }
}
