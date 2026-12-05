import 'dart:async';

import 'package:flutter/material.dart';
import 'package:ytm_mobile/services/app_state.dart';
import 'package:ytm_mobile/src/rust/api.dart';
import 'package:ytm_mobile/ui/theme.dart';
import 'package:ytm_mobile/ui/widgets/media_widgets.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scroll = ScrollController();
  Timer? _debounce;

  SearchFilterDto _filter = SearchFilterDto.songs;
  SuggestionsDto? _suggestions;
  SearchResultDto? _results;
  bool _searching = false;
  bool _loadingMore = false;
  String? _error;

  static const _filters = [
    (SearchFilterDto.songs, 'Songs'),
    (SearchFilterDto.videos, 'Videos'),
    (SearchFilterDto.albums, 'Albums'),
    (SearchFilterDto.artists, 'Artists'),
    (SearchFilterDto.playlists, 'Playlists'),
    (SearchFilterDto.podcasts, 'Podcasts'),
    (SearchFilterDto.episodes, 'Episodes'),
  ];

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _fetchSuggestions('');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 300) {
      _loadMore();
    }
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 220), () {
      if (mounted && _results == null) {
        _fetchSuggestions(value);
      }
    });
  }

  Future<void> _fetchSuggestions(String q) async {
    try {
      final res = await getSuggestions(query: q);
      if (mounted && _results == null) {
        setState(() => _suggestions = res);
      }
    } catch (_) {}
  }

  Future<void> _submitSearch(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;

    // Check if user pasted a YouTube / YouTube Music URL directly.
    try {
      final link = await resolveLink(textOrUrl: trimmed);
      if (link != null && mounted) {
        switch (link) {
          case ResolvedLinkDto_Song(:final id):
            final track = TrackDto(
              id: id,
              title: 'YouTube Track',
              artists: const [],
              thumbs: const [],
              musicVideo: false,
              video: false,
              explicit: false,
            );
            await AppServices.of(context).audio.playTrack(track);
            return;
          case ResolvedLinkDto_Album(:final id):
            navigateToTarget(context, TargetDto.album(id: id));
            return;
          case ResolvedLinkDto_Playlist(:final id):
            navigateToTarget(context, TargetDto.playlist(id: id));
            return;
          case ResolvedLinkDto_Artist(:final id):
            navigateToTarget(context, TargetDto.artist(id: id));
            return;
        }
      }
    } catch (_) {}

    if (mounted) FocusScope.of(context).unfocus();
    setState(() {
      _searching = true;
      _error = null;
    });
    try {
      final res = await search(query: trimmed, filter: _filter);
      if (mounted) {
        setState(() {
          _results = res;
          _searching = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _searching = false;
        });
      }
    }
  }

  Future<void> _loadMore() async {
    final token = _results?.continuation;
    if (_loadingMore || token == null || token.isEmpty) return;
    setState(() => _loadingMore = true);
    try {
      final next = await searchMore(token: token);
      if (mounted && _results != null) {
        setState(() {
          _results = SearchResultDto(
            tracks: [..._results!.tracks, ...next.tracks],
            cards: [..._results!.cards, ...next.cards],
            continuation: next.continuation,
          );
          _loadingMore = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 12,
        title: TextField(
          controller: _controller,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Search songs, albums, artists, or paste link',
            hintStyle: const TextStyle(color: YtmTheme.textSecondary, fontSize: 15),
            filled: true,
            fillColor: YtmTheme.surfaceHigh,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(24),
              borderSide: BorderSide.none,
            ),
            prefixIcon: const Icon(Icons.search_rounded, color: YtmTheme.textSecondary),
            suffixIcon: _controller.text.isNotEmpty || _results != null
                ? IconButton(
                    icon: const Icon(Icons.close_rounded, color: YtmTheme.textSecondary),
                    onPressed: () {
                      _controller.clear();
                      setState(() {
                        _results = null;
                        _error = null;
                      });
                      _fetchSuggestions('');
                    },
                  )
                : null,
          ),
          onChanged: (v) {
            setState(() {
              if (_results != null) _results = null;
            });
            _onQueryChanged(v);
          },
          onSubmitted: _submitSearch,
        ),
      ),
      body: Column(
        children: [
          if (_results != null || _searching)
            SizedBox(
              height: 48,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                scrollDirection: Axis.horizontal,
                itemCount: _filters.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final (filter, label) = _filters[i];
                  return ChoiceChip(
                    label: Text(label),
                    selected: _filter == filter,
                    onSelected: (_) {
                      setState(() => _filter = filter);
                      _submitSearch(_controller.text);
                    },
                  );
                },
              ),
            ),
          Expanded(child: _buildContent()),
        ],
      ),
    );
  }

  Widget _buildContent() {
    if (_searching) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: YtmTheme.textSecondary)),
        ),
      );
    }

    final results = _results;
    if (results != null) {
      if (results.tracks.isNotEmpty) {
        return ListView.builder(
          controller: _scroll,
          padding: const EdgeInsets.only(bottom: 110),
          itemCount: results.tracks.length + (_loadingMore ? 1 : 0),
          itemBuilder: (_, i) {
            if (i >= results.tracks.length) {
              return const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator()));
            }
            return TrackTile(
              track: results.tracks[i],
              onTap: () => AppServices.of(context).audio.playTrack(
                    results.tracks[i],
                    contextQueue: results.tracks,
                  ),
            );
          },
        );
      }
      if (results.cards.isNotEmpty) {
        return ListView.builder(
          controller: _scroll,
          padding: const EdgeInsets.only(bottom: 110),
          itemCount: results.cards.length + (_loadingMore ? 1 : 0),
          itemBuilder: (_, i) {
            if (i >= results.cards.length) {
              return const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator()));
            }
            final card = results.cards[i];
            return ListTile(
              leading: ArtworkImage(thumbs: card.thumbs, size: 52, radius: 8, round: card.round),
              title: Text(card.title, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: card.subtitle.isNotEmpty
                  ? Text(card.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: YtmTheme.textSecondary))
                  : null,
              onTap: () => navigateToTarget(context, card.target),
            );
          },
        );
      }
      return const Center(child: Text('No results', style: TextStyle(color: YtmTheme.textSecondary)));
    }

    final sug = _suggestions;
    if (sug == null) return const SizedBox.shrink();

    return ListView(
      padding: const EdgeInsets.only(bottom: 110),
      children: [
        for (final hit in sug.hits)
          ListTile(
            leading: ArtworkImage(thumbs: hit.thumbs, size: 48, radius: 6, round: hit.round),
            title: Text(hit.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(hit.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: YtmTheme.textSecondary)),
            onTap: () => navigateToTarget(context, hit.target),
          ),
        for (final s in sug.suggestions)
          ListTile(
            leading: Icon(
              s.forgetToken != null ? Icons.history_rounded : Icons.search_rounded,
              color: YtmTheme.textSecondary,
            ),
            title: Text(s.text),
            trailing: s.forgetToken != null
                ? IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18, color: YtmTheme.textSecondary),
                    onPressed: () async {
                      await forgetSearch(token: s.forgetToken!);
                      _fetchSuggestions(_controller.text);
                    },
                  )
                : null,
            onTap: () {
              _controller.text = s.text;
              _submitSearch(s.text);
            },
          ),
      ],
    );
  }
}
