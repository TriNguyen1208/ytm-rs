import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:ytm_mobile/src/rust/api.dart';

enum YtmRepeatMode { none, all, one }

class _CachedStream {
  final StreamUrlDto dto;
  final DateTime fetchedAt;

  const _CachedStream(this.dto, this.fetchedAt);

  bool get isFresh =>
      DateTime.now().difference(fetchedAt) < const Duration(minutes: 15);
}

class YtmAudioHandler extends BaseAudioHandler with QueueHandler, SeekHandler {
  final AudioPlayer _player = AudioPlayer(
    // Send User-Agent natively via AVURLAssetHTTPUserAgentKey on iOS (and ExoPlayer on Android)
    // instead of just_audio's local Dart HTTP proxy, which corrupts gzipped HLS .m3u8 manifests
    // (NSURLErrorCannotDecodeRawData -1015) and adds proxy overhead to every audio byte.
    useProxyForRequestHeaders: false,
    audioLoadConfiguration: const AudioLoadConfiguration(
      darwinLoadControl: DarwinLoadControl(
        automaticallyWaitsToMinimizeStalling: true,
        preferredForwardBufferDuration: Duration(seconds: 6),
        canUseNetworkResourcesForLiveStreamingWhilePaused: true,
      ),
    ),
  );
  final List<TrackDto> _tracks = [];
  final Map<String, _CachedStream> _streamCache = {};
  final Map<String, Future<StreamUrlDto>> _inFlightResolves = {};
  int _index = -1;
  bool _shuffle = false;
  YtmRepeatMode _repeat = YtmRepeatMode.none;
  List<SkipSegmentDto> _skipSegments = [];
  int _playGeneration = 0;

  final ValueNotifier<TrackDto?> currentTrack = ValueNotifier(null);
  final ValueNotifier<List<TrackDto>> trackQueue = ValueNotifier([]);
  final ValueNotifier<int> currentIndex = ValueNotifier(-1);
  final ValueNotifier<bool> shuffleEnabled = ValueNotifier(false);
  final ValueNotifier<YtmRepeatMode> repeatMode = ValueNotifier(YtmRepeatMode.none);
  final ValueNotifier<bool> loadingTrack = ValueNotifier(false);
  final ValueNotifier<String?> playbackError = ValueNotifier(null);

  Stream<Duration> get positionStream => _player.positionStream;
  Stream<Duration?> get durationStream => _player.durationStream;
  Stream<PlayerState> get playerStateStream => _player.playerStateStream;
  Duration get position => _player.position;
  Duration? get duration => _player.duration;
  bool get playing => _player.playing;

  YtmAudioHandler() {
    _init();
  }

  Future<void> _init() async {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());
    session.interruptionEventStream.listen((event) {
      if (event.begin) {
        if (event.type == AudioInterruptionType.pause ||
            event.type == AudioInterruptionType.unknown) {
          pause();
        }
      } else if (event.type == AudioInterruptionType.pause) {
        play();
      }
    });
    session.becomingNoisyEventStream.listen((_) => pause());

    _player.playbackEventStream.listen((event) {
      _broadcastState();
    });
    _player.playerStateStream.listen((state) {
      _broadcastState();
      if (state.processingState == ProcessingState.completed) {
        _handleTrackCompleted();
      }
    });
    _player.positionStream.listen(_checkSponsorBlock);
  }

  void _checkSponsorBlock(Duration pos) {
    if (_skipSegments.isEmpty || !_player.playing) return;
    final secs = pos.inMilliseconds / 1000.0;
    for (final seg in _skipSegments) {
      if (secs >= seg.startSecs && secs < seg.endSecs - 0.3) {
        _player.seek(Duration(milliseconds: (seg.endSecs * 1000).round()));
        break;
      }
    }
  }

  void _broadcastState() {
    final playing = _player.playing;
    final processingState = switch (_player.processingState) {
      ProcessingState.idle => AudioProcessingState.idle,
      ProcessingState.loading => AudioProcessingState.loading,
      ProcessingState.buffering => AudioProcessingState.buffering,
      ProcessingState.ready => AudioProcessingState.ready,
      ProcessingState.completed => AudioProcessingState.completed,
    };

    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          MediaControl.skipToPrevious,
          if (playing) MediaControl.pause else MediaControl.play,
          MediaControl.skipToNext,
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        androidCompactActionIndices: const [0, 1, 2],
        processingState: processingState,
        playing: playing,
        updatePosition: _player.position,
        bufferedPosition: _player.bufferedPosition,
        speed: _player.speed,
        queueIndex: _index >= 0 ? _index : null,
      ),
    );
  }

  Future<void> playTrack(TrackDto track, {List<TrackDto>? contextQueue}) async {
    if (contextQueue != null && contextQueue.isNotEmpty) {
      _tracks
        ..clear()
        ..addAll(contextQueue);
      _index = _tracks.indexWhere((t) => t.id == track.id);
      if (_index < 0) {
        _tracks.insert(0, track);
        _index = 0;
      }
    } else {
      _tracks
        ..clear()
        ..add(track);
      _index = 0;
      unawaited(_appendRadioAfter(track.id));
    }
    _syncQueue();
    await _loadAndPlay(_index);
  }

  Future<void> playTracks(List<TrackDto> tracks, {int startIndex = 0, bool shuffle = false}) async {
    if (tracks.isEmpty) return;
    _tracks
      ..clear()
      ..addAll(tracks);
    if (shuffle && _tracks.length > 1) {
      final first = _tracks.removeAt(startIndex.clamp(0, _tracks.length - 1));
      _tracks.shuffle(Random());
      _tracks.insert(0, first);
      _index = 0;
      _shuffle = true;
      shuffleEnabled.value = true;
    } else {
      _index = startIndex.clamp(0, _tracks.length - 1);
    }
    _syncQueue();
    await _loadAndPlay(_index);
  }

  void addToQueue(TrackDto track) {
    _tracks.add(track);
    if (_index < 0) {
      _index = 0;
      _syncQueue();
      unawaited(_loadAndPlay(0));
    } else {
      _syncQueue();
    }
  }

  void playNext(TrackDto track) {
    final insertAt = (_index + 1).clamp(0, _tracks.length);
    _tracks.insert(insertAt, track);
    if (_index < 0) {
      _index = 0;
      _syncQueue();
      unawaited(_loadAndPlay(0));
    } else {
      _syncQueue();
    }
  }

  Future<void> jumpToIndex(int index) async {
    if (index < 0 || index >= _tracks.length) return;
    _index = index;
    await _loadAndPlay(_index);
  }

  void removeFromQueue(int index) {
    if (index < 0 || index >= _tracks.length || index == _index) return;
    _tracks.removeAt(index);
    if (index < _index) {
      _index -= 1;
    }
    _syncQueue();
  }

  void toggleShuffle() {
    _shuffle = !_shuffle;
    shuffleEnabled.value = _shuffle;
    if (_shuffle && _tracks.length > 2 && _index >= 0) {
      final current = _tracks[_index];
      final rest = List<TrackDto>.from(_tracks)..removeAt(_index);
      rest.shuffle(Random());
      _tracks
        ..clear()
        ..add(current)
        ..addAll(rest);
      _index = 0;
      _syncQueue();
    }
  }

  void cycleRepeatMode() {
    _repeat = switch (_repeat) {
      YtmRepeatMode.none => YtmRepeatMode.all,
      YtmRepeatMode.all => YtmRepeatMode.one,
      YtmRepeatMode.one => YtmRepeatMode.none,
    };
    repeatMode.value = _repeat;
  }

  void _syncQueue() {
    trackQueue.value = List.unmodifiable(_tracks);
    currentIndex.value = _index;
    queue.add(_tracks.map(_toMediaItem).toList());
  }

  MediaItem _toMediaItem(TrackDto t) {
    final art = _pickThumbUrl(t.thumbs, 544);
    return MediaItem(
      id: t.id,
      title: t.title,
      artist: t.artists.map((a) => a.name).join(', '),
      album: t.album?.name,
      duration: t.durationSecs != null ? Duration(seconds: t.durationSecs!) : null,
      artUri: art != null ? Uri.tryParse(art) : null,
    );
  }

  Future<void> _appendRadioAfter(String videoId) async {
    try {
      final radio = await getRadioQueue(videoId: videoId);
      final existing = _tracks.map((t) => t.id).toSet();
      final additions = radio.where((t) => !existing.contains(t.id)).toList();
      if (additions.isNotEmpty) {
        _tracks.addAll(additions);
        _syncQueue();
        _prefetchUpcoming();
      }
    } catch (e) {
      debugPrint('radio queue error: $e');
    }
  }

  Future<StreamUrlDto> _resolveStream(
    String videoId, {
    required bool preferOpus,
    bool forceRefresh = false,
  }) {
    if (!forceRefresh) {
      final cached = _streamCache[videoId];
      if (cached != null && cached.isFresh) {
        return Future.value(cached.dto);
      }
      final existing = _inFlightResolves[videoId];
      if (existing != null) {
        return existing;
      }
    } else {
      _streamCache.remove(videoId);
    }

    final future = resolveStreamUrl(videoId: videoId, preferOpus: preferOpus)
        .then((dto) {
      if (_streamCache.length >= 64) {
        _streamCache.remove(_streamCache.keys.first);
      }
      _streamCache[videoId] = _CachedStream(dto, DateTime.now());
      return dto;
    }).whenComplete(() {
      _inFlightResolves.remove(videoId);
    });
    _inFlightResolves[videoId] = future;
    return future;
  }

  void _prefetchUpcoming() {
    if (_tracks.isEmpty || _index < 0) return;
    final preferOpus = !kIsWeb && Platform.isAndroid;
    for (var offset = 1; offset <= 2; offset++) {
      var nextIdx = _index + offset;
      if (nextIdx >= _tracks.length) {
        if (_repeat == YtmRepeatMode.all) {
          nextIdx %= _tracks.length;
        } else {
          break;
        }
      }
      if (nextIdx == _index) continue;
      final id = _tracks[nextIdx].id;
      final cached = _streamCache[id];
      if ((cached == null || !cached.isFresh) &&
          !_inFlightResolves.containsKey(id)) {
        unawaited(
          _resolveStream(id, preferOpus: preferOpus).then((_) {}, onError: (_) {}),
        );
      }
    }
  }

  Future<void> _setPlayerSource(StreamUrlDto stream) async {
    if (stream.localPath != null && stream.localPath!.isNotEmpty) {
      await _player.setFilePath(stream.localPath!);
    } else {
      await _player.setAudioSource(
        AudioSource.uri(
          Uri.parse(stream.url),
          headers: {
            if (stream.userAgent.isNotEmpty) 'User-Agent': stream.userAgent,
          },
        ),
      );
    }
  }

  Future<void> _loadAndPlay(int idx) async {
    if (idx < 0 || idx >= _tracks.length) return;
    final gen = ++_playGeneration;
    final track = _tracks[idx];
    currentTrack.value = track;
    currentIndex.value = idx;
    loadingTrack.value = true;
    playbackError.value = null;
    _skipSegments = [];
    mediaItem.add(_toMediaItem(track));

    try {
      // Pause current track immediately without blocking URL resolution.
      if (_player.playing) {
        unawaited(_player.pause());
      }
      final preferOpus = !kIsWeb && Platform.isAndroid;
      final wasCached = _streamCache[track.id]?.isFresh ?? false;
      var stream = await _resolveStream(track.id, preferOpus: preferOpus);
      if (gen != _playGeneration) return;

      final dur = Duration(milliseconds: stream.durationMs.toInt());
      mediaItem.add(_toMediaItem(track).copyWith(duration: dur));

      try {
        await _setPlayerSource(stream);
      } catch (_) {
        if (gen != _playGeneration) return;
        if (!wasCached) rethrow;
        // Cached URL may have expired or bound to an old network IP (Wi-Fi -> 5G):
        // evict and retry once with a fresh resolve.
        stream = await _resolveStream(
          track.id,
          preferOpus: preferOpus,
          forceRefresh: true,
        );
        if (gen != _playGeneration) return;
        await _setPlayerSource(stream);
      }
      if (gen != _playGeneration) return;

      unawaited(_player.play());
      _prefetchUpcoming();
      unawaited(reportPlayback(videoId: track.id).catchError((_) {}));
      unawaited(
        getSponsorblockSegments(videoId: track.id).then((segs) {
          if (gen == _playGeneration) {
            _skipSegments = segs;
          }
        }).catchError((_) {}),
      );
      if (_index >= _tracks.length - 2) {
        unawaited(_appendRadioAfter(track.id));
      }
    } catch (e) {
      if (gen == _playGeneration) {
        playbackError.value = e.toString();
      }
    } finally {
      if (gen == _playGeneration) {
        loadingTrack.value = false;
      }
    }
  }

  Future<void> _handleTrackCompleted() async {
    if (_repeat == YtmRepeatMode.one) {
      await _player.seek(Duration.zero);
      await _player.play();
      return;
    }
    await skipToNext();
  }

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> stop() async {
    await _player.stop();
    await super.stop();
  }

  @override
  Future<void> skipToNext() async {
    if (_tracks.isEmpty) return;
    if (_index + 1 < _tracks.length) {
      _index += 1;
      await _loadAndPlay(_index);
    } else if (_repeat == YtmRepeatMode.all) {
      _index = 0;
      await _loadAndPlay(_index);
    }
  }

  @override
  Future<void> skipToPrevious() async {
    if (_tracks.isEmpty) return;
    if (_player.position.inSeconds > 3) {
      await _player.seek(Duration.zero);
      return;
    }
    if (_index > 0) {
      _index -= 1;
      await _loadAndPlay(_index);
    } else if (_repeat == YtmRepeatMode.all) {
      _index = _tracks.length - 1;
      await _loadAndPlay(_index);
    } else {
      await _player.seek(Duration.zero);
    }
  }

  @override
  Future<void> skipToQueueItem(int index) => jumpToIndex(index);

  static String? _pickThumbUrl(List<ThumbDto> thumbs, int minPx) {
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
}
