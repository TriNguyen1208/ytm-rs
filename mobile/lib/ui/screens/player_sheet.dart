import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:ytm_mobile/services/app_state.dart';
import 'package:ytm_mobile/services/audio_handler.dart';
import 'package:ytm_mobile/src/rust/api.dart';
import 'package:ytm_mobile/ui/theme.dart';
import 'package:ytm_mobile/ui/widgets/media_widgets.dart';

void showPlayerSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: YtmTheme.background,
    builder: (_) => const PlayerSheet(),
  );
}

class PlayerSheet extends StatefulWidget {
  const PlayerSheet({super.key});

  @override
  State<PlayerSheet> createState() => _PlayerSheetState();
}

class _PlayerSheetState extends State<PlayerSheet> with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  String? _rating;
  String? _ratingTrackId;
  bool _loadingRating = false;

  String? _lyricsTrackId;
  bool _loadingLyrics = false;
  List<LyricsSourceDto> _lyricsSources = [];
  int _selectedSourceIdx = 0;
  LyricsTranslationDto? _translation;
  bool _showTranslation = false;

  double? _draggingMs;
  final ScrollController _lyricsScroll = ScrollController();
  int _lastScrolledLyricIdx = -1;
  List<GlobalKey> _lyricKeys = [];

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _lyricsScroll.dispose();
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _ensureTrackData(TrackDto track) async {
    if (_ratingTrackId != track.id && !_loadingRating) {
      _ratingTrackId = track.id;
      _rating = null;
      _loadingRating = true;
      getSongRating(videoId: track.id).then((val) {
        if (mounted && _ratingTrackId == track.id) {
          setState(() {
            _rating = val;
            _loadingRating = false;
          });
        }
      }).catchError((_) {
        if (mounted && _ratingTrackId == track.id) {
          setState(() => _loadingRating = false);
        }
      });
    }

    if (_lyricsTrackId != track.id && !_loadingLyrics) {
      _lyricsTrackId = track.id;
      _lyricsSources = [];
      _selectedSourceIdx = 0;
      _translation = null;
      _showTranslation = false;
      _loadingLyrics = true;
      getLyrics(track: track).then((sources) {
        if (mounted && _lyricsTrackId == track.id) {
          setState(() {
            _lyricsSources = sources;
            _loadingLyrics = false;
          });
        }
      }).catchError((_) {
        if (mounted && _lyricsTrackId == track.id) {
          setState(() => _loadingLyrics = false);
        }
      });
    }
  }

  Future<void> _toggleLike(TrackDto track) async {
    final nextLike = _rating != 'like';
    setState(() => _rating = nextLike ? 'like' : null);
    try {
      await setSongLike(videoId: track.id, like: nextLike);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Rating failed: $e')));
      }
    }
  }

  Future<void> _toggleDislike(TrackDto track) async {
    setState(() => _rating = _rating == 'dislike' ? null : 'dislike');
    try {
      await dislikeSong(videoId: track.id);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Rating failed: $e')));
      }
    }
  }

  Future<void> _toggleTranslate(TrackDto track, LyricsSourceDto src) async {
    if (_showTranslation) {
      setState(() => _showTranslation = false);
      return;
    }
    if (_translation != null) {
      setState(() => _showTranslation = true);
      return;
    }
    try {
      final lang = Localizations.localeOf(context).languageCode;
      final res = await translateLyrics(
        cacheKey: '${track.id}_${src.providerKey}',
        lines: src.lines.map((l) => l.text).toList(),
        lang: src.language,
        targetLang: lang,
      );
      if (mounted) {
        setState(() {
          _translation = res;
          _showTranslation = true;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Translate failed: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final services = AppServices.of(context);
    final audio = services.audio;

    return ValueListenableBuilder<TrackDto?>(
      valueListenable: audio.currentTrack,
      builder: (context, track, _) {
        if (track == null) {
          return const Center(child: Text('Nothing playing'));
        }
        _ensureTrackData(track);

        return Column(
          children: [
            const SizedBox(height: 8),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 30),
                    onPressed: () => Navigator.pop(context),
                  ),
                  Expanded(
                    child: TabBar(
                      controller: _tabs,
                      indicatorColor: YtmTheme.accent,
                      labelColor: YtmTheme.textPrimary,
                      unselectedLabelColor: YtmTheme.textSecondary,
                      dividerColor: Colors.transparent,
                      tabs: const [
                        Tab(text: 'Player'),
                        Tab(text: 'Lyrics'),
                        Tab(text: 'Queue'),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.more_vert_rounded),
                    onPressed: () => showTrackMenu(context, track, closeParentModal: true),
                  ),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                controller: _tabs,
                children: [
                  _buildPlayerTab(context, services, audio, track),
                  _buildLyricsTab(context, audio, track),
                  _buildQueueTab(context, audio),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildPlayerTab(
    BuildContext context,
    AppServices services,
    YtmAudioHandler audio,
    TrackDto track,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320, maxHeight: 320),
            child: AspectRatio(
              aspectRatio: 1,
              child: ArtworkImage(thumbs: track.thumbs, size: 320, radius: 16, minPx: 720),
            ),
          ),
          Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          track.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w700,
                            color: YtmTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        GestureDetector(
                          onTap: () {
                            final artistId = track.artists
                                .where((a) => a.id != null)
                                .map((a) => a.id!)
                                .firstOrNull;
                            if (artistId == null) return;
                            Navigator.of(context, rootNavigator: true).pop();
                            navigateToTarget(
                              context,
                              TargetDto.artist(id: artistId),
                              useActiveTabNavigator: true,
                            );
                          },
                          child: Text(
                            track.artists.map((a) => a.name).join(', '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 15, color: YtmTheme.textSecondary),
                          ),
                        ),
                      ],
                    ),
                  ),
                  ValueListenableBuilder<Set<String>>(
                    valueListenable: services.downloadedIds,
                    builder: (_, downloaded, __) {
                      final done = downloaded.contains(track.id);
                      return IconButton(
                        icon: Icon(
                          done ? Icons.download_done_rounded : Icons.download_rounded,
                          color: done ? YtmTheme.accent : YtmTheme.textSecondary,
                        ),
                        onPressed: () async {
                          final messenger = ScaffoldMessenger.of(context);
                          try {
                            if (done) {
                              await deleteDownloadedTrack(videoId: track.id);
                              messenger.showSnackBar(const SnackBar(content: Text('Removed download')));
                            } else {
                              messenger.showSnackBar(const SnackBar(content: Text('Downloading...')));
                              await downloadTrack(track: track, preferOpus: !kIsWeb && Platform.isAndroid);
                              messenger.showSnackBar(const SnackBar(content: Text('Downloaded for offline play')));
                            }
                            await services.refreshDownloads();
                          } catch (e) {
                            messenger.showSnackBar(SnackBar(content: Text('Error: $e')));
                          }
                        },
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  IconButton(
                    icon: Icon(
                      _rating == 'like' ? Icons.thumb_up_rounded : Icons.thumb_up_outlined,
                      color: _rating == 'like' ? YtmTheme.accent : YtmTheme.textSecondary,
                    ),
                    onPressed: () => _toggleLike(track),
                  ),
                  IconButton(
                    icon: Icon(
                      _rating == 'dislike' ? Icons.thumb_down_rounded : Icons.thumb_down_outlined,
                      color: _rating == 'dislike' ? YtmTheme.accent : YtmTheme.textSecondary,
                    ),
                    onPressed: () => _toggleDislike(track),
                  ),
                  IconButton(
                    tooltip: 'Save to playlist',
                    icon: const Icon(Icons.playlist_add_rounded, color: YtmTheme.textSecondary),
                    onPressed: () => showAddToPlaylistSheet(context, track),
                  ),
                  const Spacer(),
                  ValueListenableBuilder<String?>(
                    valueListenable: audio.playbackError,
                    builder: (_, err, __) {
                      if (err == null) return const SizedBox.shrink();
                      return Flexible(
                        child: TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: YtmTheme.accent,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          icon: const Icon(Icons.refresh_rounded, size: 16),
                          label: Text(
                            err,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12),
                          ),
                          onPressed: audio.retryCurrentTrack,
                        ),
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
          StreamBuilder<Duration>(
            stream: audio.positionStream,
            builder: (_, posSnap) {
              final pos = _draggingMs != null
                  ? Duration(milliseconds: _draggingMs!.round())
                  : (posSnap.data ?? audio.position);
              final total = audio.duration ??
                  (track.durationSecs != null ? Duration(seconds: track.durationSecs!) : Duration.zero);
              final maxMs = total.inMilliseconds.toDouble().clamp(1.0, double.infinity);
              final valMs = (_draggingMs ?? pos.inMilliseconds.toDouble()).clamp(0.0, maxMs);
              return Column(
                children: [
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 3.5,
                      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                      activeTrackColor: YtmTheme.accent,
                      inactiveTrackColor: Colors.white24,
                      thumbColor: YtmTheme.textPrimary,
                    ),
                    child: Slider(
                      value: valMs,
                      max: maxMs,
                      onChanged: (v) => setState(() => _draggingMs = v),
                      onChangeEnd: (v) {
                        setState(() => _draggingMs = null);
                        audio.seek(Duration(milliseconds: v.round()));
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(formatDurationMs(pos), style: const TextStyle(color: YtmTheme.textSecondary, fontSize: 12)),
                        Text(formatDurationMs(total), style: const TextStyle(color: YtmTheme.textSecondary, fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              ValueListenableBuilder<bool>(
                valueListenable: audio.shuffleEnabled,
                builder: (_, shuf, __) => IconButton(
                  icon: Icon(Icons.shuffle_rounded, color: shuf ? YtmTheme.accent : YtmTheme.textSecondary),
                  onPressed: audio.toggleShuffle,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.skip_previous_rounded, size: 36),
                onPressed: audio.skipToPrevious,
              ),
              ValueListenableBuilder<bool>(
                valueListenable: audio.loadingTrack,
                builder: (_, loading, __) {
                  if (loading) {
                    return const SizedBox(
                      width: 64,
                      height: 64,
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  return StreamBuilder<PlayerState>(
                    stream: audio.playerStateStream,
                    builder: (_, snap) {
                      final isPlaying = snap.data?.playing ?? audio.playing;
                      return FilledButton(
                        style: FilledButton.styleFrom(
                          shape: const CircleBorder(),
                          padding: const EdgeInsets.all(16),
                          backgroundColor: YtmTheme.textPrimary,
                          foregroundColor: YtmTheme.background,
                        ),
                        onPressed: () => isPlaying ? audio.pause() : audio.play(),
                        child: Icon(isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 34),
                      );
                    },
                  );
                },
              ),
              IconButton(
                icon: const Icon(Icons.skip_next_rounded, size: 36),
                onPressed: audio.skipToNext,
              ),
              ValueListenableBuilder<YtmRepeatMode>(
                valueListenable: audio.repeatMode,
                builder: (_, rep, __) => IconButton(
                  icon: Icon(
                    rep == YtmRepeatMode.one ? Icons.repeat_one_rounded : Icons.repeat_rounded,
                    color: rep != YtmRepeatMode.none ? YtmTheme.accent : YtmTheme.textSecondary,
                  ),
                  onPressed: audio.cycleRepeatMode,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _buildLyricsTab(BuildContext context, YtmAudioHandler audio, TrackDto track) {
    if (_loadingLyrics) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_lyricsSources.isEmpty) {
      return const Center(
        child: Text('No lyrics found for this track.', style: TextStyle(color: YtmTheme.textSecondary)),
      );
    }
    final src = _lyricsSources[_selectedSourceIdx.clamp(0, _lyricsSources.length - 1)];
    final isSynced = src.syncKind != 'none';
    if (_lyricKeys.length != src.lines.length) {
      _lyricKeys = List.generate(src.lines.length, (_) => GlobalKey());
      _lastScrolledLyricIdx = -1;
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 36,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _lyricsSources.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, i) {
                      final s = _lyricsSources[i];
                      final selected = i == _selectedSourceIdx;
                      return ChoiceChip(
                        label: Text(s.providerName, style: const TextStyle(fontSize: 12)),
                        selected: selected,
                        onSelected: (_) => setState(() {
                          _selectedSourceIdx = i;
                          _translation = null;
                          _showTranslation = false;
                        }),
                      );
                    },
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Translate / Romanize',
                icon: Icon(
                  Icons.translate_rounded,
                  color: _showTranslation ? YtmTheme.accent : YtmTheme.textSecondary,
                ),
                onPressed: () => _toggleTranslate(track, src),
              ),
            ],
          ),
        ),
        Expanded(
          child: StreamBuilder<Duration>(
            stream: audio.positionStream,
            builder: (_, posSnap) {
              final posMs = (posSnap.data ?? audio.position).inMilliseconds;
              int activeIdx = -1;
              if (isSynced) {
                for (int i = 0; i < src.lines.length; i++) {
                  if (posMs >= src.lines[i].startMs) {
                    activeIdx = i;
                  } else {
                    break;
                  }
                }
              }
              if (isSynced && activeIdx >= 0 && activeIdx != _lastScrolledLyricIdx) {
                _lastScrolledLyricIdx = activeIdx;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (!mounted || activeIdx >= _lyricKeys.length) return;
                  final ctx = _lyricKeys[activeIdx].currentContext;
                  if (ctx != null) {
                    Scrollable.ensureVisible(
                      ctx,
                      alignment: 0.35,
                      duration: const Duration(milliseconds: 350),
                      curve: Curves.easeOutCubic,
                    );
                  }
                });
              }
              return SingleChildScrollView(
                controller: _lyricsScroll,
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (int i = 0; i < src.lines.length; i++)
                      Builder(
                        key: _lyricKeys[i],
                        builder: (_) {
                          final line = src.lines[i];
                          final active = i == activeIdx;
                          final trans = _showTranslation && _translation != null && i < _translation!.translated.length
                              ? _translation!.translated[i]
                              : null;
                          final roman = line.romanization ??
                              (_showTranslation && _translation != null && i < _translation!.romanized.length
                                  ? _translation!.romanized[i]
                                  : null);

                          return InkWell(
                            onTap: isSynced ? () => audio.seek(Duration(milliseconds: line.startMs)) : null,
                            borderRadius: BorderRadius.circular(8),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    line.instrumental ? '• • •' : line.text,
                                    style: TextStyle(
                                      fontSize: active ? 21 : 17,
                                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                                      color: active
                                          ? YtmTheme.textPrimary
                                          : YtmTheme.textSecondary.withValues(alpha: isSynced ? 0.65 : 0.9),
                                      height: 1.35,
                                    ),
                                  ),
                                  if (roman != null && roman.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 3),
                                      child: Text(
                                        roman,
                                        style: const TextStyle(color: YtmTheme.textSecondary, fontSize: 13),
                                      ),
                                    ),
                                  if (trans != null && trans.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 3),
                                      child: Text(
                                        trans,
                                        style: TextStyle(color: YtmTheme.accent.withValues(alpha: 0.9), fontSize: 13.5),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    if (src.songwriters.isNotEmpty || src.unisonSubmitter != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 24, bottom: 32),
                        child: Text(
                          [
                            if (src.songwriters.isNotEmpty) 'Written by: ${src.songwriters.join(', ')}',
                            if (src.unisonSubmitter != null) 'Lyrics via Unison (${src.unisonSubmitter})',
                          ].join('\n'),
                          style: const TextStyle(color: YtmTheme.textSecondary, fontSize: 12),
                        ),
                      )
                    else
                      const SizedBox(height: 32),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildQueueTab(BuildContext context, YtmAudioHandler audio) {
    return ValueListenableBuilder<List<TrackDto>>(
      valueListenable: audio.trackQueue,
      builder: (_, queue, __) {
        return ValueListenableBuilder<int>(
          valueListenable: audio.currentIndex,
          builder: (_, activeIndex, __) {
            if (queue.isEmpty) {
              return const Center(
                child: Text('Queue is empty', style: TextStyle(color: YtmTheme.textSecondary)),
              );
            }
            return ListView.builder(
              itemCount: queue.length,
              itemBuilder: (_, i) {
                final t = queue[i];
                final isCurrent = i == activeIndex;
                return TrackTile(
                  track: t,
                  onTap: () => audio.jumpToIndex(i),
                  trailing: isCurrent
                      ? const Padding(
                          padding: EdgeInsets.only(right: 8),
                          child: Icon(Icons.volume_up_rounded, color: YtmTheme.accent, size: 20),
                        )
                      : IconButton(
                          icon: const Icon(Icons.close_rounded, color: YtmTheme.textSecondary, size: 18),
                          onPressed: () => audio.removeFromQueue(i),
                        ),
                );
              },
            );
          },
        );
      },
    );
  }
}
