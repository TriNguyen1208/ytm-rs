import 'package:flutter/material.dart';
import 'package:ytm_mobile/services/app_state.dart';
import 'package:ytm_mobile/src/rust/api.dart';
import 'package:ytm_mobile/ui/screens/moods_screen.dart';
import 'package:ytm_mobile/ui/screens/settings_screen.dart';
import 'package:ytm_mobile/ui/theme.dart';
import 'package:ytm_mobile/ui/widgets/media_widgets.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ScrollController _scroll = ScrollController();
  HomeFeedDto? _feed;
  String? _selectedParams;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 350) {
      _loadMore();
    }
  }

  Future<void> _load({String? params}) async {
    setState(() {
      _loading = true;
      _error = null;
      _selectedParams = params;
    });
    try {
      final res = await getHome(params: params);
      if (mounted) {
        setState(() {
          _feed = res;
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

  Future<void> _loadMore() async {
    final token = _feed?.continuation;
    if (_loadingMore || token == null || token.isEmpty) return;
    setState(() => _loadingMore = true);
    try {
      final next = await getHomeMore(token: token);
      if (mounted && _feed != null) {
        setState(() {
          _feed = HomeFeedDto(
            chips: _feed!.chips,
            shelves: [..._feed!.shelves, ...next.shelves],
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
    final auth = AppServices.of(context).auth;
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Image.asset(
              'assets/icon.png',
              width: 28,
              height: 28,
              filterQuality: FilterQuality.none,
            ),
            const SizedBox(width: 8),
            const Text('Aeri', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 21)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Moods & genres',
            icon: const Icon(Icons.explore_outlined),
            onPressed: () {
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MoodsScreen()));
            },
          ),
          ValueListenableBuilder<AccountInfoDto?>(
            valueListenable: auth.account,
            builder: (_, acc, __) {
              return IconButton(
                tooltip: 'Settings & Account',
                icon: acc?.avatarUrl != null
                    ? CircleAvatar(radius: 14, backgroundImage: NetworkImage(acc!.avatarUrl!))
                    : const Icon(Icons.account_circle_outlined, size: 27),
                onPressed: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const SettingsScreen()),
                  );
                  _load(params: _selectedParams);
                },
              );
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _load(params: _selectedParams),
        child: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _feed == null) {
      return ListView(
        children: [
          const SizedBox(height: 120),
          Icon(Icons.cloud_off_rounded, size: 48, color: YtmTheme.textSecondary),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: YtmTheme.textSecondary)),
          ),
          const SizedBox(height: 16),
          Center(
            child: FilledButton(
              onPressed: () => _load(params: _selectedParams),
              child: const Text('Retry'),
            ),
          ),
        ],
      );
    }

    final feed = _feed;
    if (feed == null) return const SizedBox.shrink();

    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.only(bottom: 110),
      itemCount: (feed.chips.isNotEmpty ? 1 : 0) + feed.shelves.length + (_loadingMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (feed.chips.isNotEmpty && index == 0) {
          return SizedBox(
            height: 48,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              scrollDirection: Axis.horizontal,
              itemCount: feed.chips.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final chip = feed.chips[i];
                return FilterChip(
                  label: Text(chip.title),
                  selected: chip.selected,
                  onSelected: (_) {
                    _load(params: chip.selected ? null : chip.params);
                  },
                );
              },
            ),
          );
        }
        final shelfIdx = feed.chips.isNotEmpty ? index - 1 : index;
        if (shelfIdx >= feed.shelves.length) {
          return const Padding(
            padding: EdgeInsets.all(20),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        return _ShelfSection(shelf: feed.shelves[shelfIdx]);
      },
    );
  }
}

class _ShelfSection extends StatelessWidget {
  final ShelfDto shelf;
  const _ShelfSection({required this.shelf});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (shelf.strapline != null && shelf.strapline!.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text(
                    shelf.strapline!.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 11,
                      letterSpacing: 0.9,
                      fontWeight: FontWeight.w600,
                      color: YtmTheme.textSecondary,
                    ),
                  ),
                ),
              Text(
                shelf.title,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: YtmTheme.textPrimary,
                ),
              ),
            ],
          ),
        ),
        if (shelf.isSongs) _buildSongsGrid(context) else _buildCardsCarousel(),
      ],
    );
  }

  Widget _buildCardsCarousel() {
    return SizedBox(
      height: 212,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: shelf.cards.length,
        separatorBuilder: (_, __) => const SizedBox(width: 14),
        itemBuilder: (_, i) => CardTile(card: shelf.cards[i], width: 146),
      ),
    );
  }

  Widget _buildSongsGrid(BuildContext context) {
    final rows = shelf.songRows.toInt().clamp(1, 5);
    final tracks = shelf.tracks;
    final cols = (tracks.length / rows).ceil();
    final colWidth = (MediaQuery.of(context).size.width * 0.84).clamp(280.0, 380.0);

    return SizedBox(
      height: rows * 64.0,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        scrollDirection: Axis.horizontal,
        itemCount: cols,
        separatorBuilder: (_, __) => const SizedBox(width: 6),
        itemBuilder: (_, colIdx) {
          final start = colIdx * rows;
          final end = (start + rows).clamp(0, tracks.length);
          final slice = tracks.sublist(start, end);
          return SizedBox(
            width: colWidth,
            child: Column(
              children: slice
                  .map(
                    (t) => SizedBox(
                      height: 64,
                      child: TrackTile(
                        track: t,
                        onTap: () => AppServices.of(context).audio.playTrack(t, contextQueue: tracks),
                      ),
                    ),
                  )
                  .toList(),
            ),
          );
        },
      ),
    );
  }
}
