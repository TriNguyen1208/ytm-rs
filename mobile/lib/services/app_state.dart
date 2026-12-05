import 'package:flutter/material.dart';
import 'package:ytm_mobile/services/audio_handler.dart';
import 'package:ytm_mobile/services/auth_service.dart';
import 'package:ytm_mobile/src/rust/api.dart';

class AppServices extends InheritedWidget {
  final AuthService auth;
  final YtmAudioHandler audio;
  final ValueNotifier<Set<String>> downloadedIds;
  final ValueNotifier<int> libraryVersion;
  final ValueNotifier<Set<String>> savedCollectionIds;
  final ValueNotifier<bool> restrictedMode;
  final GlobalKey<NavigatorState>? Function()? activeTabNavigator;

  const AppServices({
    super.key,
    required this.auth,
    required this.audio,
    required this.downloadedIds,
    required this.libraryVersion,
    required this.savedCollectionIds,
    required this.restrictedMode,
    this.activeTabNavigator,
    required super.child,
  });

  static AppServices of(BuildContext context) {
    final widget = context.dependOnInheritedWidgetOfExactType<AppServices>();
    assert(widget != null, 'AppServices not found in widget tree');
    return widget!;
  }

  void notifyLibraryChanged() {
    libraryVersion.value = libraryVersion.value + 1;
  }

  Future<void> refreshDownloads() async {
    try {
      final list = await getDownloadedTracks();
      downloadedIds.value = list.map((e) => e.track.id).toSet();
    } catch (_) {}
  }

  Future<void> refreshSavedCollections() async {
    try {
      if (!await isLoggedIn()) {
        savedCollectionIds.value = {};
        return;
      }
      final lib = await getLibrary();
      final ids = <String>{};
      for (final card in [...lib.playlists, ...lib.albums, ...lib.podcasts]) {
        switch (card.target) {
          case TargetDto_Playlist(:final id):
            ids.add(_normalizeCollectionId(id));
          case TargetDto_Album(:final id):
            ids.add(_normalizeCollectionId(id));
          default:
            break;
        }
      }
      savedCollectionIds.value = ids;
    } catch (_) {}
  }

  bool isCollectionSaved(CollectionDto col) {
    final saved = savedCollectionIds.value;
    if (saved.contains(_normalizeCollectionId(col.id))) return true;
    final saveId = col.saveId;
    if (saveId != null && saved.contains(_normalizeCollectionId(saveId))) {
      return true;
    }
    return false;
  }

  void markCollectionSaved(CollectionDto col, bool isSaved) {
    final next = Set<String>.from(savedCollectionIds.value);
    final ids = [
      _normalizeCollectionId(col.id),
      if (col.saveId != null && col.saveId!.isNotEmpty)
        _normalizeCollectionId(col.saveId!),
    ];
    if (isSaved) {
      next.addAll(ids);
    } else {
      next.removeAll(ids);
    }
    savedCollectionIds.value = next;
    notifyLibraryChanged();
  }

  static String _normalizeCollectionId(String id) {
    if (id.startsWith('VL') && id.length > 2) return id.substring(2);
    if (id.startsWith('MPSP') && id.length > 4) return id.substring(4);
    return id;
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
