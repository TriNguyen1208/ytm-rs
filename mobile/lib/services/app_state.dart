import 'package:flutter/material.dart';
import 'package:ytm_mobile/services/audio_handler.dart';
import 'package:ytm_mobile/services/auth_service.dart';
import 'package:ytm_mobile/src/rust/api.dart';

class AppServices extends InheritedWidget {
  final AuthService auth;
  final YtmAudioHandler audio;
  final ValueNotifier<Set<String>> downloadedIds;

  const AppServices({
    super.key,
    required this.auth,
    required this.audio,
    required this.downloadedIds,
    required super.child,
  });

  static AppServices of(BuildContext context) {
    final widget = context.dependOnInheritedWidgetOfExactType<AppServices>();
    assert(widget != null, 'AppServices not found in widget tree');
    return widget!;
  }

  Future<void> refreshDownloads() async {
    try {
      final list = await getDownloadedTracks();
      downloadedIds.value = list.map((e) => e.track.id).toSet();
    } catch (_) {}
  }

  @override
  bool updateShouldNotify(AppServices oldWidget) => false;
}

String? bestThumbUrl(List<ThumbDto> thumbs, {int minPx = 360}) {
  if (thumbs.isEmpty) return null;
  ThumbDto? best;
  for (final t in thumbs) {
    if (t.width >= minPx && (best == null || t.width < best.width)) {
      best = t;
    }
  }
  best ??= thumbs.reduce((a, b) => a.width >= b.width ? a : b);
  return best.url;
}

String formatDuration(int? secs) {
  if (secs == null || secs <= 0) return '';
  final m = secs ~/ 60;
  final s = secs % 60;
  return '$m:${s.toString().padLeft(2, '0')}';
}

String formatDurationMs(Duration d) {
  final total = d.inSeconds.clamp(0, 86400);
  final m = total ~/ 60;
  final s = total % 60;
  return '$m:${s.toString().padLeft(2, '0')}';
}
