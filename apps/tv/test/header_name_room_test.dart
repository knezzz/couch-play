import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/ui/fora/fora_screen.dart';
import 'package:tv/ui/jeka/jeka_screen.dart';
import 'package:tv/ui/join_corner.dart';
import 'package:tv/ui/skala/skala_screen.dart';
import 'package:tv/ui/tv_theme.dart';

import 'corner_room.dart';

/// A normal 16-letter name shows whole in the header of Fora, Jeka and Skala at 1920, with the address line
/// (640 px) beside it: the name's slot is every pixel the header has left, not a share of it.
const _name = 'Konstantina Mari';

List<PlayerInfo> _ps() => [for (var i = 0; i < 4; i++) PlayerInfo(i, i == 0 ? _name : 'Ivo$i', i, true, 0, character: characterIds[i])];

Future<void> _whole(WidgetTester t, Widget screen) async {
  t.view
    ..physicalSize = const Size(1920, 1080)
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: tvTheme(), home: JoinAddress(address: '192.168.100.100:8080', child: screen)));
  await t.pump(const Duration(milliseconds: 300));
  // The header's name is the first in the tree (Fora's reveal repeats it further down).
  final text = find.text(_name).first;
  expect(find.text(_name), findsWidgets);
  expect(t.renderObject<RenderParagraph>(find.descendant(of: text, matching: find.byType(RichText))).didExceedMaxLines, isFalse, reason: 'the name is cut');
  expect(t.getRect(text).width, greaterThan(250), reason: 'the name is drawn at full size');
  expect(t.takeException(), isNull);
}

void main() {
  testWidgets('Jeka: the guesser\'s name shows whole', (t) async {
    await t.runAsync(loadFonts);
    final ps = _ps();
    await _whole(
      t,
      JekaScreen(JekaBoard(
        stage: JekaStageView.write,
        number: 3,
        total: 8,
        guesser: ps[0],
        players: ps,
        totals: {for (final p in ps) p.id: 12},
        seconds: 45,
        secondsLeft: 22,
        answered: const {2},
        clueCount: 3,
        host: ps[1],
        clues: const ['pedala'],
      )),
    );
  });

  testWidgets('Skala: the giver\'s name shows whole', (t) async {
    await t.runAsync(loadFonts);
    final ps = _ps();
    await _whole(
      t,
      SkalaScreen(SkalaBoard(
        number: 3,
        total: 12,
        giver: ps[0],
        left: 'Hladno',
        right: 'Vruće',
        clue: 'juha',
        players: ps,
        totals: {for (final p in ps) p.id: 12},
        seconds: 30,
        secondsLeft: 17,
        answered: const {1},
      )),
    );
  });

  testWidgets('Fora: the pair\'s name shows whole at the reveal', (t) async {
    await t.runAsync(loadFonts);
    final ps = _ps();
    await _whole(
      t,
      ForaScreen(ForaBoard(
        stage: ForaStageView.reveal,
        round: 2,
        rounds: 3,
        pair: 4,
        pairs: 8,
        prompt: 'Najgore ime za zubara',
        players: ps,
        totals: {for (final p in ps) p.id: 12},
        seconds: 60,
        secondsLeft: 33,
        answered: const {2, 3},
        voters: const {2, 3},
        voted: const {3},
        ballot: const ['Doktor Zubić', 'Zubo Zubić'],
        group: [ps[0]],
        entries: [
          ForaEntryView(ps[0], 'Doktor Zubić', [ps[2]], 1, true),
          ForaEntryView(ps[1], 'Zubo Zubić', const [], 0, false),
        ],
      )),
    );
  });
}
