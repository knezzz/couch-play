import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/ui/home_screen.dart';
import 'package:tv/ui/tv_theme.dart';

import 'corner_room.dart';

/// The Skala, Fora and Jeka cards' art (Skala: scale and needle) stays clear of every text and of the pager dots, in every frame (PM, Task 70).
void main() {
  for (final (game, rects) in [(GameKind.skala, skalaArtRects), (GameKind.fora, foraArtRects), (GameKind.jeka, jekaArtRects)])
  for (final n in [3, 4, 8, 16]) {
    testWidgets('${game.name} home card, $n players: the art touches no text and no pager dot, in any frame', (t) async {
      await t.runAsync(loadFonts);
      t.view
        ..physicalSize = const Size(1920, 1080)
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(
        theme: tvTheme(),
        home: HomeScreen(
          joinUrl: 'http://192.168.100.100:8080/',
          players: [for (var i = 0; i < n; i++) PlayerInfo(i, i == 1 ? 'Aleksandra Marić' : 'Igrac$i', i, true, 0, character: characterIds[i])],
          settings: const GameSettings(),
          selected: game,
          hostId: 0,
          hostView: HostView.home,
          onOpenSettings: null,
          onSelect: (_) {},
          onPlay: (_) {},
        ),
      ));
      for (var frame = 0; frame < 12; frame++) {
        await t.pump(const Duration(milliseconds: 250));
        expect(t.takeException(), isNull);
        // The dots themselves (the row is as wide as the screen, the dots are in its middle).
        final dots = [for (final e in find.descendant(of: find.byKey(const ValueKey('page-dots')), matching: find.byType(Container)).evaluate()) t.getRect(find.byWidget(e.widget))];
        expect(dots, isNotEmpty);
        final texts = [
          for (final e in find.byType(Text).evaluate())
            if (t.getSize(find.byWidget(e.widget)).width > 0) (((e.widget as Text).data ?? '${(e.widget as Text).textSpan?.toPlainText()}'), t.getRect(find.byWidget(e.widget))),
        ];
        expect(texts, isNotEmpty);
        for (final art in rects) {
          for (final d in dots) {
            expect(art.overlaps(d), isFalse, reason: 'frame $frame: $art touches a pager dot $d');
          }
          for (final (text, r) in texts) {
            expect(art.overlaps(r), isFalse, reason: 'frame $frame: $art touches "$text" $r');
          }
        }
      }
    });
  }
}
