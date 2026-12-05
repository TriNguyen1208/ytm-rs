import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ytm_mobile/services/app_state.dart';
import 'package:ytm_mobile/src/rust/api.dart';
import 'package:ytm_mobile/ui/theme.dart';

void main() {
  test('duration formatting helpers format mm:ss cleanly', () {
    expect(formatDuration(null), '');
    expect(formatDuration(0), '');
    expect(formatDuration(65), '1:05');
    expect(formatDuration(180), '3:00');
    expect(formatDurationMs(const Duration(seconds: 125)), '2:05');
  });

  test('bestThumbUrl selects smallest thumbnail meeting minPx or largest fallback', () {
    const thumbs = [
      ThumbDto(url: 'https://example.com/60.jpg', width: 60, height: 60),
      ThumbDto(url: 'https://example.com/300.jpg', width: 300, height: 300),
      ThumbDto(url: 'https://example.com/720.jpg', width: 720, height: 720),
    ];
    expect(bestThumbUrl(thumbs, minPx: 250), 'https://example.com/300.jpg');
    expect(bestThumbUrl(thumbs, minPx: 1000), 'https://example.com/720.jpg');
    expect(bestThumbUrl(const []), isNull);
  });

  testWidgets('YtmTheme dark renders Material widgets cleanly', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: YtmTheme.dark(),
        home: const Scaffold(body: Center(child: Text('YT Music Mobile'))),
      ),
    );
    expect(find.text('YT Music Mobile'), findsOneWidget);
  });
}
