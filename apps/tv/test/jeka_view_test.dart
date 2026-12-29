import 'dart:io';
import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/session/jeka_match.dart';
import 'package:tv/ui/jeka/jeka_view.dart';

// Real Roboto (from FLUTTER_ROOT): the test font is far wider than the real one.
Future<void> _fonts() async {
  final dir = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
  final r = FontLoader('Roboto');
  for (final w in ['Regular', 'Medium', 'Bold', 'Black']) {
    r.addFont(Future.value(ByteData.sublistView(File('$dir/Roboto-$w.ttf').readAsBytesSync())));
  }
  await r.load();
}

void main() {
  testWidgets('JekaView: no word before the reveal, no clue text before the guess step, authors only at the reveal', (t) async {
    await t.runAsync(_fonts);
    t.view
      ..physicalSize = const Size(1920, 1080)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final m = JekaMatch(
      ids: [1, 2, 3, 4, 5],
      pack: JekaPack('t', 'T', [for (var i = 0; i < 12; i++) 'Zvjezdarnica$i']),
      hostId: 1,
      send: (_, __) {},
      clock: () => Duration.zero,
      random: Random(1),
    )..start();
    final players = [for (var i = 1; i <= 5; i++) PlayerInfo(i, 'Igrac$i', i, true, 0, character: characterIds[i])];
    Future<void> show() async {
      await t.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: DefaultTextStyle.merge(style: const TextStyle(fontFamily: 'Roboto'), child: JekaView(match: m, players: players))));
      await t.pump(const Duration(seconds: 1));
      expect(t.takeException(), isNull);
    }

    final writers = [for (final i in m.ids) if (i != m.guesserId) i];
    await show();
    expect(find.textContaining('Zvjezdarnica'), findsNothing);
    m.onClue(writers[0], const JekaClue('nebo'));
    m.onClue(writers[1], const JekaClue('Nebo')); // identical: both crossed
    m.onClue(writers[2], const JekaClue('teleskop'));
    m.onClue(writers[3], const JekaClue('zvijezde'));
    await show();
    expect(find.textContaining('Zvjezdarnica'), findsNothing, reason: 'writing is over: the checking step');
    expect(find.text('Domaćin provjerava tragove'), findsOneWidget);
    expect(find.text('teleskop'), findsNothing, reason: 'clues stay off the TV while the host checks');
    expect(find.text('2 traga'), findsOneWidget, reason: 'the identical pair is already out');

    await t.pump(const Duration(seconds: JekaGame.crossSeconds));
    await show();
    expect(m.stage, JekaStageTv.guess);
    expect(find.text('teleskop'), findsOneWidget);
    expect(find.text('nebo'), findsNothing, reason: 'the identical pair is crossed out');
    expect(find.textContaining('Zvjezdarnica'), findsNothing);

    m.onGuess(m.guesserId, const JekaGuess('nešto'));
    await show();
    expect(m.stage, JekaStageTv.reveal);
    expect(find.textContaining('Zvjezdarnica'), findsOneWidget, reason: 'the word is on the TV from the reveal');
    expect(t.widget<Text>(find.text('nebo')).style!.decoration, TextDecoration.lineThrough, reason: 'crossed clues are shown struck out');
    expect(t.widget<Text>(find.text('Nebo')).style!.decoration, TextDecoration.lineThrough);
    await t.pumpWidget(const SizedBox());
    m.dispose();
  });
}
