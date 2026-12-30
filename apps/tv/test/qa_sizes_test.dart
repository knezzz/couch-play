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

  for (final (n, scorers) in [(4, 4), (8, 8), (16, 6), (16, 16)]) {
    testWidgets('Quiz strip at $n players, $scorers scoring: every text at least 40 px, nothing overlaps', (t) async {
      await t.runAsync(loadFonts);
      final ps = _ps(n);
      await _at(t, Scaffold(body: Padding(padding: const EdgeInsets.all(48), child: Align(alignment: Alignment.bottomCenter, child: ScoreStrip(players: ps, totals: {for (final p in ps) p.id: 11700}, points: {for (final p in ps.take(scorers)) p.id: 880})))));
      // The gains are on screen while the chips show (they fade after 3 s, by design: see below).
      expect(find.text('+880'), findsNWidgets(scorers), reason: '$n players: one +880 per scorer');
      expect(t.widget<FadeTransition>(find.byKey(const ValueKey('strip-chip-0')).first.evaluate().isEmpty ? find.byType(FadeTransition).first : find.ancestor(of: find.byKey(const ValueKey('strip-chip-0')), matching: find.byType(FadeTransition)).first).opacity.value, 1.0);
      final texts = [for (final e in find.descendant(of: find.byKey(const ValueKey('score-strip')), matching: find.byType(Text)).evaluate()) e];
      expect(texts, isNotEmpty);
      if (n == 16 && scorers == 16) {
        final tops = {for (var i = 0; i < 16; i++) t.getTopLeft(find.byKey(ValueKey('strip-tile-$i'))).dy};
        expect(tops, hasLength(4), reason: 'all 16 scoring: four rows of 4');
      }
      final rects = <String, Rect>{};
      for (final e in texts) {
        final w = e.widget as Text;
        final r = t.getRect(find.byWidget(w));
        rects['${w.data}#${rects.length}'] = r;
        final fs = w.style?.fontSize ?? 40;
        // A 40 px line is drawn 40 * its height factor tall; a shrunk text is shorter.
        expect(fs, 40);
        expect(r.height, greaterThanOrEqualTo(40 * (w.style?.height ?? 1.0) - 0.5), reason: '$n players: "${w.data}" drawn ${r.height} px (fontSize $fs)');
      }
      final list = rects.entries.toList();
      for (var i = 0; i < list.length; i++) {
        for (var j = i + 1; j < list.length; j++) {
          expect(list[i].value.deflate(1).overlaps(list[j].value.deflate(1)), isFalse, reason: '$n players: ${list[i].key} overlaps ${list[j].key}');
        }
      }
    });
  }

  testWidgets('Quiz strip: the +N chips fade after 3 s (by design): a render taken later shows totals only', (t) async {
    await t.runAsync(loadFonts);
    final ps = _ps(4);
    await _at(t, Scaffold(body: ScoreStrip(players: ps, totals: {for (final p in ps) p.id: 11700}, points: {for (final p in ps) p.id: 880})));
    FadeTransition chip() => t.widget<FadeTransition>(find.ancestor(of: find.byKey(const ValueKey('strip-chip-0')), matching: find.byType(FadeTransition)).first);
    expect(chip().opacity.value, 1.0);
    await t.pump(const Duration(seconds: 4));
    expect(chip().opacity.value, 0.0);
  });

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
