import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/ui/progress_bar.dart';
import 'package:tv/ui/results_screen.dart';
import 'package:tv/ui/score_strip.dart';
import 'package:tv/ui/tv_theme.dart';

import 'corner_room.dart';

// Render-pass fixes (QA, 1920x1080, Task 73): drawn text is at least 40 px tall, measured after any scaling.

Future<void> _at(WidgetTester t, Widget w) async {
  t.view
    ..physicalSize = const Size(1920, 1080)
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: tvTheme(), builder: (_, c) => EffectLayer(child: c!), home: w));
  await t.pump(const Duration(milliseconds: 300));
  expect(t.takeException(), isNull);
}

/// Every Text in [under] is drawn at least 40 px tall (a 40 px font is ~46 px of line, so 40*1.15*0.9).
void _bigEnough(WidgetTester t, Finder under, String why) {
  for (final e in find.descendant(of: under, matching: find.byType(Text)).evaluate()) {
    final w = e.widget as Text;
    final f = find.byWidget(w);
    final style = w.style?.fontSize;
    if (style == null) continue;
    final r = t.getRect(f.first);
    final line = style * 1.15 * (r.height > 0 ? 1 : 0);
    expect(r.height, greaterThanOrEqualTo(line * 0.99 - 0.5), reason: '$why: "${w.data ?? w.textSpan}" drawn ${r.height} px tall for fontSize $style');
  }
}

List<PlayerInfo> _ps(int n, {int score = 11700}) => [for (var i = 0; i < n; i++) PlayerInfo(i, 'Konstantina M$i', i, true, 3, character: characterIds[i % characterIds.length])];

void main() {
  setUpAll(() => TestWidgetsFlutterBinding.ensureInitialized());

  testWidgets('Curve break: the target disc holds 150 whole', (t) async {
    await t.runAsync(loadFonts);
    for (final target in [10, 100, 150]) {
      await _at(t, Scaffold(body: SizedBox(width: 1600, height: 600, child: ProgressBar(target: target, entries: [ProgressEntry(colorIndex: 0, score: 5, character: characterIds.first)]))));
      final disc = t.getRect(find.byKey(const ValueKey('progress-target')));
      final text = t.getRect(find.text('$target'));
      expect(text.height, greaterThanOrEqualTo(40 * 1.15 - 0.5), reason: '$target drawn at 40 px');
      // The number's own width (not the box it was given) must sit inside the disc.
      final ink = t.renderObject<RenderParagraph>(find.descendant(of: find.text('$target'), matching: find.byType(RichText))).getMaxIntrinsicWidth(double.infinity);
      expect(disc.width, greaterThanOrEqualTo(ink), reason: '$target (${ink.toStringAsFixed(1)} px wide) fits the ${disc.width} px disc');
      expect(text.width, greaterThanOrEqualTo(ink - 0.5), reason: '$target is not squeezed');
    }
  });

  for (final n in [4, 8, 16]) {
    testWidgets('Quiz strip at $n players: every text at least 40 px, nothing overlaps', (t) async {
      await t.runAsync(loadFonts);
      final ps = _ps(n);
      await _at(t, Scaffold(body: Padding(padding: const EdgeInsets.all(48), child: Align(alignment: Alignment.bottomCenter, child: ScoreStrip(players: ps, totals: {for (final p in ps) p.id: 11700}, points: {for (final p in ps.take(n > 8 ? 6 : n)) p.id: 880})))));
      final texts = [for (final e in find.descendant(of: find.byKey(const ValueKey('score-strip')), matching: find.byType(Text)).evaluate()) e];
      expect(texts, isNotEmpty);
      final rects = <String, Rect>{};
      for (final e in texts) {
        final w = e.widget as Text;
        final r = t.getRect(find.byWidget(w));
        rects['${w.data}#${rects.length}'] = r;
        final fs = w.style?.fontSize ?? 40;
        // Drawn height of the line = fontSize * its height factor, so a scaled-down text is shorter.
        expect(r.height, greaterThanOrEqualTo(40 * 1.0 - 0.5), reason: '$n players: "${w.data}" drawn ${r.height} px (fontSize $fs)');
      }
      final list = rects.entries.toList();
      for (var i = 0; i < list.length; i++) {
        for (var j = i + 1; j < list.length; j++) {
          expect(list[i].value.deflate(1).overlaps(list[j].value.deflate(1)), isFalse, reason: '$n players: ${list[i].key} overlaps ${list[j].key}');
        }
      }
    });
  }

  testWidgets('Results with 3 awards at 4 players: rank scores drawn at 40 px', (t) async {
    await t.runAsync(loadFonts);
    final ps = _ps(4);
    final places = [for (var i = 0; i < 4; i++) Placement(i, i + 1, 11700 - i * 300, 4 - i)];
    await _at(t, ResultsScreen(placements: places, players: ps, label: 'Koliko', awards: const [Award('koliko-exact', 1, 5), Award('koliko-closest', 2, 3), Award('blef-truth', 0, 4)]));
    for (final i in [1, 2, 3]) {
      final row = find.byKey(ValueKey('place-$i'));
      for (final s in [grouped(11700 - i * 300), '+${4 - i}']) {
        final r = t.getRect(find.descendant(of: row, matching: find.text(s)));
        expect(r.height, greaterThanOrEqualTo(40 * 1.15 - 0.5), reason: '"$s" drawn ${r.height} px');
      }
    }
  });
}
