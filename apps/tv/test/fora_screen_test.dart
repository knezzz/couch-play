import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/ui/fora/fora_screen.dart';

PlayerInfo _p(int i, String n) => PlayerInfo(i, n, i, true, 0, character: characterIds[i]);

final _ps = [for (var i = 0; i < 16; i++) _p(i, 'Igrac$i')];

ForaBoard _b(ForaStageView stage, {int n = 6, Set<int> answered = const {}, Set<int> voted = const {}, List<String> ballot = const [], List<ForaEntryView> entries = const [], int secondsLeft = 33}) => ForaBoard(
      stage: stage,
      round: 1,
      rounds: 2,
      pair: 1,
      pairs: 4,
      prompt: 'Najgore ime za zubara',
      players: _ps.take(n).toList(),
      totals: const {0: 3},
      seconds: 60,
      secondsLeft: secondsLeft,
      answered: answered,
      voters: {for (final p in _ps.take(n).skip(2)) p.id},
      voted: voted,
      ballot: ballot,
      group: [_ps[0], _ps[1]],
      entries: entries,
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

Future<void> _show(WidgetTester t, ForaBoard b) async {
  await t.runAsync(_fonts);
  t.view
    ..physicalSize = const Size(1920, 1080)
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: DefaultTextStyle.merge(style: const TextStyle(fontFamily: 'Roboto'), child: ForaScreen(b))));
  expect(t.takeException(), isNull);
}

void main() {
  testWidgets('writing: the prompt, who has written, no names with answers', (t) async {
    await _show(t, _b(ForaStageView.write, answered: {2}));
    expect(find.text('Najgore ime za zubara'), findsOneWidget);
    expect(find.text('Runda 1 od 2 · par 1 od 4'), findsOneWidget);
    expect(find.byKey(const ValueKey('done-2-yes')), findsOneWidget);
    expect(find.byKey(const ValueKey('done-3-no')), findsOneWidget);
    expect(find.text('33 s'), findsOneWidget);
  });

  testWidgets('voting: answers by letter without names; only voters are in the strip', (t) async {
    await _show(t, _b(ForaStageView.vote, ballot: ['Dr. Bol', 'Zubo Zubić'], voted: {3}));
    expect(find.text('„Dr. Bol“'), findsOneWidget);
    expect(find.text('B'), findsOneWidget);
    expect(find.textContaining('Igrac0'), findsNothing, reason: 'the pair is not named before the reveal');
    expect(find.byKey(const ValueKey('done-0-no')), findsNothing, reason: 'the pair does not vote');
    expect(find.byKey(const ValueKey('done-3-yes')), findsOneWidget);
  });

  testWidgets('a trio: three cards fit', (t) async {
    await _show(t, _b(ForaStageView.vote, ballot: ['Jedan', 'Dva', 'Tri']));
    expect(find.byKey(const ValueKey('card-2')), findsOneWidget);
  });

  testWidgets('reveal with 16 players: names, 6 voter faces then +N, the room bonus', (t) async {
    final voters = _ps.skip(2).take(8).toList();
    await _show(
        t,
        _b(ForaStageView.reveal, n: 16, entries: [
          ForaEntryView(_ps[0], 'Dr. Bol', voters, 10, true),
          ForaEntryView(_ps[1], 'Zubo Zubić', const [], 0, false),
        ]));
    expect(find.text('A · Igrac0'), findsOneWidget);
    expect(find.text('B · Igrac1'), findsOneWidget);
    expect(find.text('+2'), findsOneWidget, reason: '8 voters, 6 faces, +2 more');
    expect(find.text('8 glasova'), findsOneWidget);
    expect(find.text('+8 +2'), findsOneWidget);
    expect(find.text('Cijela soba za jedan odgovor: +2'), findsOneWidget);
    expect(find.text('0 glasova'), findsOneWidget);
  });

  testWidgets('a long prompt and a long answer still fit', (t) async {
    final b = _b(ForaStageView.vote, ballot: ['Najduži mogući odgovor od šezdeset znakova, baš toliko ih ima ovdje!!', 'x']);
    await _show(t, ForaBoard(stage: b.stage, round: 1, rounds: 3, pair: 8, pairs: 8, prompt: 'Najgore ime za zubara koji je ujedno i pjevač na svadbama u Slavoniji', players: b.players, totals: b.totals, seconds: 15, secondsLeft: 3, voters: b.voters, ballot: b.ballot));
  });
}
