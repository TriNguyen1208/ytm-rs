import 'package:flutter/material.dart';
import 'package:ytm_mobile/services/app_state.dart';
import 'package:ytm_mobile/src/rust/api.dart';
import 'package:ytm_mobile/ui/theme.dart';
import 'package:ytm_mobile/ui/widgets/media_widgets.dart';

class ArtistScreen extends StatefulWidget {
  final String artistId;
  const ArtistScreen({super.key, required this.artistId});

  @override
  State<ArtistScreen> createState() => _ArtistScreenState();
}

class _ArtistScreenState extends State<ArtistScreen> {
  ArtistPageDto? _artist;
  bool _loading = true;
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
      final a = await getArtist(id: widget.artistId);
      if (mounted) {
        setState(() {
          _artist = a;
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

  bool _subscribing = false;

  String? _resolveChannelId(ArtistPageDto a) {
    if (a.channelId != null && a.channelId!.isNotEmpty) return a.channelId!;
    if (a.id.startsWith('UC')) return a.id;
    return null;
  }

  Future<void> _toggleSubscribe(ArtistPageDto a) async {
    if (_subscribing) return;
    final services = AppServices.of(context);
    final messenger = ScaffoldMessenger.of(context);
    if (services.auth.account.value == null) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Please sign in with Google to save artists to your library.'),
        ),
      );
      return;
    }
    final chId = _resolveChannelId(a);
    if (chId == null || chId.isEmpty) return;
    final next = !a.subscribed;
    setState(() => _subscribing = true);
    try {
      await setArtistSubscribed(channelId: chId, subscribed: next);
      services.notifyLibraryChanged();
      if (mounted) {
        setState(() {
          _artist = ArtistPageDto(
            id: a.id,
            name: a.name,
            banner: a.banner,
            subscribers: a.subscribers,
            subscribed: next,
            channelId: chId,
            description: a.description,
            topSongs: a.topSongs,
            topPlaylist: a.topPlaylist,
            albums: a.albums,
            videos: a.videos,
            library_: a.library_,
            playlists: a.playlists,
            similar: a.similar,
          );
        });
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              next ? 'Saved ${a.name} to library' : 'Removed ${a.name} from library',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(SnackBar(content: Text('Failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _subscribing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final artist = _artist;
    final audio = AppServices.of(context).audio;

    return Scaffold(
      appBar: AppBar(title: Text(artist?.name ?? '')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null || artist == null
              ? Center(child: Text(_error ?? 'Failed to load artist'))
              : ListView(
                  padding: const EdgeInsets.only(bottom: 110),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
                      child: Column(
                        children: [
                          ArtworkImage(thumbs: artist.banner, size: 140, round: true, minPx: 544),
                          const SizedBox(height: 14),
                          Text(
                            artist.name,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
                          ),
                          if (artist.subscribers != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              '${_formatCount(artist.subscribers!)} subscribers',
                              style: const TextStyle(color: YtmTheme.textSecondary, fontSize: 13),
                            ),
                          ],
                          const SizedBox(height: 12),
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              if (artist.topSongs.isNotEmpty)
                                FilledButton.icon(
                                  icon: const Icon(Icons.play_arrow_rounded),
                                  label: const Text('Play'),
                                  onPressed: () => audio.playTracks(artist.topSongs),
                                ),
                              if (artist.topSongs.length > 1)
                                OutlinedButton.icon(
                                  icon: const Icon(Icons.shuffle_rounded),
                                  label: const Text('Shuffle'),
                                  onPressed: () => audio.playTracks(artist.topSongs, shuffle: true),
                                ),
                              if (_resolveChannelId(artist) != null)
                                OutlinedButton.icon(
                                  icon: _subscribing
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(strokeWidth: 2),
                                        )
                                      : Icon(
                                          artist.subscribed
                                              ? Icons.check_rounded
                                              : Icons.person_add_alt_1_rounded,
                                          color: artist.subscribed ? YtmTheme.accent : null,
                                        ),
                                  onPressed: _subscribing ? null : () => _toggleSubscribe(artist),
                                  label: Text(artist.subscribed ? 'Subscribed' : 'Subscribe'),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (artist.topSongs.isNotEmpty) ...[
                      const Padding(
                        padding: EdgeInsets.fromLTRB(16, 16, 16, 6),
                        child: Text('Top songs', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
                      ),
                      ...artist.topSongs.asMap().entries.map(
                            (e) => TrackTile(
                              track: e.value,
                              onTap: () => audio.playTracks(artist.topSongs, startIndex: e.key),
                            ),
                          ),
                    ],
                    _cardCarousel('Albums', artist.albums),
                    _cardCarousel('Videos', artist.videos),
                    _cardCarousel('Playlists', artist.playlists),
                    _cardCarousel('Similar artists', artist.similar),
                  ],
                ),
    );
  }

  Widget _cardCarousel(String title, List<CardDto> cards) {
    if (cards.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
          child: Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
        ),
        SizedBox(
          height: 210,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: cards.length,
            separatorBuilder: (_, __) => const SizedBox(width: 14),
            itemBuilder: (_, i) => CardTile(card: cards[i]),
          ),
        ),
      ],
    );
  }

  String _formatCount(BigInt n) {
    final v = n.toInt();
    if (v >= 1000000) return '${(v / 1000000).toStringAsFixed(1)}M';
    if (v >= 1000) return '${(v / 1000).toStringAsFixed(1)}K';
    return v.toString();
  }
}
