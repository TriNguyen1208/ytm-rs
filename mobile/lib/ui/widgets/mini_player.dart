import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:ytm_mobile/services/app_state.dart';
import 'package:ytm_mobile/src/rust/api.dart';
import 'package:ytm_mobile/ui/screens/player_sheet.dart';
import 'package:ytm_mobile/ui/theme.dart';
import 'package:ytm_mobile/ui/widgets/media_widgets.dart';

class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final audio = AppServices.of(context).audio;
    return ValueListenableBuilder<TrackDto?>(
      valueListenable: audio.currentTrack,
      builder: (context, track, _) {
        if (track == null) return const SizedBox.shrink();

        return GestureDetector(
          onTap: () => showPlayerSheet(context),
          child: Container(
            margin: const EdgeInsets.fromLTRB(8, 0, 8, 6),
            decoration: BoxDecoration(
              color: YtmTheme.surfaceHigh,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.4),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  child: Row(
                    children: [
                      ArtworkImage(thumbs: track.thumbs, size: 44, radius: 8, minPx: 180),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              track.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                                color: YtmTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              track.artists.map((a) => a.name).join(', '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: YtmTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      ValueListenableBuilder<String?>(
                        valueListenable: audio.playbackError,
                        builder: (_, err, __) {
                          if (err != null) {
                            return IconButton(
                              tooltip: 'Retry playback',
                              icon: const Icon(
                                Icons.refresh_rounded,
                                size: 26,
                                color: YtmTheme.accent,
                              ),
                              onPressed: audio.retryCurrentTrack,
                            );
                          }
                          return ValueListenableBuilder<bool>(
                            valueListenable: audio.loadingTrack,
                            builder: (_, loading, __) {
                              if (loading) {
                                return const Padding(
                                  padding: EdgeInsets.all(10),
                                  child: SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(strokeWidth: 2.2),
                                  ),
                                );
                              }
                              return StreamBuilder<PlayerState>(
                                stream: audio.playerStateStream,
                                builder: (_, snap) {
                                  final isPlaying = snap.data?.playing ?? audio.playing;
                                  return IconButton(
                                    icon: Icon(
                                      isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                      size: 28,
                                      color: YtmTheme.textPrimary,
                                    ),
                                    onPressed: () => isPlaying ? audio.pause() : audio.play(),
                                  );
                                },
                              );
                            },
                          );
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.skip_next_rounded, size: 26, color: YtmTheme.textPrimary),
                        onPressed: audio.skipToNext,
                      ),
                    ],
                  ),
                ),
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(bottom: Radius.circular(12)),
                  child: StreamBuilder<Duration>(
                    stream: audio.positionStream,
                    builder: (_, posSnap) {
                      final pos = posSnap.data ?? audio.position;
                      final total = audio.duration ??
                          (track.durationSecs != null ? Duration(seconds: track.durationSecs!) : Duration.zero);
                      final progress = total.inMilliseconds > 0
                          ? (pos.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0)
                          : 0.0;
                      return LinearProgressIndicator(
                        value: progress,
                        minHeight: 2.5,
                        backgroundColor: Colors.white12,
                        valueColor: const AlwaysStoppedAnimation<Color>(YtmTheme.accent),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
