import 'package:flutter/material.dart';
import 'package:ytm_mobile/src/rust/api.dart';
import 'package:ytm_mobile/ui/theme.dart';
import 'package:ytm_mobile/ui/widgets/media_widgets.dart';

class MoodsScreen extends StatefulWidget {
  const MoodsScreen({super.key});

  @override
  State<MoodsScreen> createState() => _MoodsScreenState();
}

class _MoodsScreenState extends State<MoodsScreen> {
  List<MoodGroupDto>? _groups;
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
      final groups = await getMoods();
      if (mounted) {
        setState(() {
          _groups = groups;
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Moods & Genres')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                  itemCount: _groups?.length ?? 0,
                  itemBuilder: (_, i) {
                    final g = _groups![i];
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          child: Text(
                            g.title,
                            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
                          ),
                        ),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: g.moods.map((m) {
                            final stripeColor = m.color != 0 ? Color(m.color) : YtmTheme.accent;
                            return InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(builder: (_) => _MoodDetailScreen(params: m.params, title: m.title)),
                              ),
                              child: Container(
                                width: (MediaQuery.of(context).size.width - 42) / 2,
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                                decoration: BoxDecoration(
                                  color: YtmTheme.surfaceHigh,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border(left: BorderSide(color: stripeColor, width: 5)),
                                ),
                                child: Text(
                                  m.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    );
                  },
                ),
    );
  }
}

class _MoodDetailScreen extends StatefulWidget {
  final String params;
  final String title;
  const _MoodDetailScreen({required this.params, required this.title});

  @override
  State<_MoodDetailScreen> createState() => _MoodDetailScreenState();
}

class _MoodDetailScreenState extends State<_MoodDetailScreen> {
  MoodPageDto? _page;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    getMoodPage(params: widget.params).then((p) {
      if (mounted) {
        setState(() {
          _page = p;
          _loading = false;
        });
      }
    }).catchError((e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_page?.title.isNotEmpty == true ? _page!.title : widget.title)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 100),
                  itemCount: _page?.shelves.length ?? 0,
                  itemBuilder: (_, i) {
                    final s = _page!.shelves[i];
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
                          child: Text(s.title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
                        ),
                        if (s.isSongs)
                          ...s.tracks.map((t) => TrackTile(track: t))
                        else
                          SizedBox(
                            height: 210,
                            child: ListView.separated(
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              scrollDirection: Axis.horizontal,
                              itemCount: s.cards.length,
                              separatorBuilder: (_, __) => const SizedBox(width: 14),
                              itemBuilder: (_, j) => CardTile(card: s.cards[j]),
                            ),
                          ),
                      ],
                    );
                  },
                ),
    );
  }
}
