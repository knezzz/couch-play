import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/ui/jeka/jeka_screen.dart';

PlayerInfo _p(int i, String n) => PlayerInfo(i, n, i, true, 0, character: characterIds[i]);

final _ps = [for (var i = 0; i < 16; i++) _p(i, 'Igrac$i')];

JekaBoard _b(JekaStageView stage, {int n = 5, Set<int> answered = const {}, int clueCount = 0, List<String> clues = const [], JekaRevealData? reveal}) => JekaBoard(
      stage: stage,
      number: 3,
      total: 8,
      guesser: _ps[0],
      players: _ps.take(n).toList(),
      totals: const {0: 16},
      seconds: 45,
      secondsLeft: 22,
      answered: answered,
      clueCount: clueCount,
      host: _ps[1],
      clues: clues,
      reveal: reveal,
    );

// Real Roboto (from FLUTTER_ROOT): the test font is far wider than the real one.
Future<void> _fonts() async {
  final dir = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
  final r = FontLoader('Roboto');
  for (final w in ['Regular', 'Medium', 'Bold', 'Black']) {
    r.addFont(Future.value(ByteData.sublistView(File('$dir/Roboto-$w.ttf').readAsBytesSync())));
  }
  await r.load();
}

Future<void> _show(WidgetTester t, JekaBoard b, {Size size = const Size(1920, 1080)}) async {
  await t.runAsync(_fonts);
  t.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: DefaultTextStyle.merge(style: const TextStyle(fontFamily: 'Roboto'), child: JekaScreen(b))));
  final ex = t.takeException();
  expect(ex, isNull, reason: '$ex');
}

void main() {
  testWidgets('writing: no word, no clue text, who has written (the guesser is not in the strip)', (t) async {
    await _show(t, _b(JekaStageView.write, answered: {2}));
    expect(find.text('Igrac0 pogađa riječ'), findsOneWidget);
    expect(find.byKey(const ValueKey('done-2-yes')), findsOneWidget);
    expect(find.byKey(const ValueKey('done-3-no')), findsOneWidget);
    expect(find.byKey(const ValueKey('done-0-no')), findsNothing);
    expect(find.byKey(const ValueKey('word')), findsNothing);
  });

  testWidgets('checking: only the number of clues, as blank tiles', (t) async {
    await _show(t, _b(JekaStageView.check, clueCount: 5));
    expect(find.text('Domaćin provjerava tragove'), findsOneWidget);
    expect(find.text('5 tragova'), findsOneWidget);
    expect(find.byKey(const ValueKey('tile-4')), findsOneWidget);
    expect(find.byKey(const ValueKey('tile-5')), findsNothing);
  });

  testWidgets('guessing: the surviving clues, no authors, no word', (t) async {
    await _show(t, _b(JekaStageView.guess, clues: ['pedala', 'sajla', 'vozač']));
    expect(find.text('pedala'), findsOneWidget);
    expect(find.text('Igrac0 upisuje pogodak'), findsOneWidget);
    expect(find.byKey(const ValueKey('word')), findsNothing);
  });

  testWidgets('reveal: the word, the guess, crossed clues struck out without points', (t) async {
    final r = JekaRevealData(word: 'bicikl', guess: 'bicikl', right: true, guesserPoints: 2, entries: [
      JekaEntryView(_ps[1], 'pedala', false, 1),
      JekaEntryView(_ps[2], 'sajla', false, 1),
      JekaEntryView(_ps[3], 'kotač', true, 0),
    ]);
    await _show(t, _b(JekaStageView.reveal, reveal: r));
    expect(find.text('bicikl'), findsOneWidget, reason: 'the word; the guess line is a check icon, then "Igrac0: bicikl"');
    final line = find.byKey(const ValueKey('guess'));
    expect(t.widget<Text>(line).textSpan!.toPlainText(includePlaceholders: false), 'Igrac0: bicikl');
    expect(find.descendant(of: line, matching: find.byIcon(Icons.check)), findsOneWidget);
    expect(find.text('+1'), findsNWidgets(4), reason: 'two pills and two score cards');
    expect(find.text('+2'), findsOneWidget);
    final crossed = t.widget<Text>(find.text('kotač'));
    expect(crossed.style!.decoration, TextDecoration.lineThrough);
  });

  testWidgets('16 players: 15 clues and the cards still fit', (t) async {
    final r = JekaRevealData(word: 'bicikl', guess: null, right: false, guesserPoints: 0, entries: [for (var i = 1; i < 16; i++) JekaEntryView(_ps[i], 'trag broj $i', i % 4 == 0, i % 4 == 0 ? 0 : 0)]);
    await _show(t, _b(JekaStageView.reveal, n: 16, reveal: r));
    await _show(t, _b(JekaStageView.check, n: 16, clueCount: 15));
    await _show(t, _b(JekaStageView.guess, n: 16, clues: [for (var i = 1; i < 16; i++) 'trag broj $i']));
  });

  testWidgets('reveal with a crossed clue at 4 players fits at both sizes (the crossed note line included)', (t) async {
    final r = JekaRevealData(word: 'bicikl', guess: 'bicikl', right: true, guesserPoints: 2, entries: [
      JekaEntryView(_ps[1], 'pedala', false, 1),
      JekaEntryView(_ps[2], 'sajla', false, 1),
      JekaEntryView(_ps[3], 'kotač', true, 0),
    ]);
    // The line test's case: three clues of the pack's usual length, one crossed, a wrong long guess.
    final r2 = JekaRevealData(word: 'Bicikl', guess: 'Biciklistička staza', right: false, guesserPoints: 0, entries: [
      JekaEntryView(_ps[1], 'trag broj 1', false, 2),
      JekaEntryView(_ps[2], 'trag broj 2', true, 0),
      JekaEntryView(_ps[3], 'trag broj 3', false, 2),
    ]);
    for (final size in const [Size(1920, 1080), Size(960, 540)]) {
      await _show(t, _b(JekaStageView.reveal, n: 4, reveal: r2), size: size);
      await _show(t, _b(JekaStageView.reveal, n: 4, reveal: r), size: size);
    }
  });
}
