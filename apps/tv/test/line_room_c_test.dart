import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/strings.dart';
import 'package:tv/ui/fora/fora_screen.dart';
import 'package:tv/ui/jeka/jeka_screen.dart';
import 'package:tv/ui/results_screen.dart';

import 'corner_room.dart';

// The address line (JoinLine) in the header of Fora and Jeka and the footer of Results, at every stage.

List<PlayerInfo> _ps(int n) => [for (var i = 0; i < n; i++) PlayerInfo(i, n > 8 ? 'Igrac$i' : 'Igrac wwwwwwww$i', i, true, 10 - i % 5, character: characterIds[i % characterIds.length])];

Future<void> _scenes(WidgetTester t, Map<String, Widget> scenes) async {
  await t.runAsync(loadFonts);
  final found = <String>[];
  for (final e in scenes.entries) {
    found.addAll((await lineProblems(t, e.value)).map((l) => '[${e.key}] $l'));
  }
  expect(found, isEmpty, reason: 'the address line:\n${found.join('\n')}');
}

const _prompt = 'Najgore ime za zubara koji radi u malom mjestu kraj Čakovca';

ForaBoard _fora(ForaStageView stage, int n) {
  final ps = _ps(n);
  final ent = [
    for (var i = 0; i < 2; i++)
      ForaEntryView(ps[i], 'Doktor Bolislav Zubić Treći od Međimurja', ps.skip(2).take(n > 8 ? 12 : 3).toList(), n > 8 ? 12 : 3, i == 0),
  ];
  return ForaBoard(
    stage: stage,
    round: 2,
    rounds: 3,
    pair: 4,
    pairs: 8,
    prompt: stage == ForaStageView.write ? null : _prompt,
    players: ps,
    totals: {for (final p in ps) p.id: 12},
    seconds: 60,
    secondsLeft: 33,
    answered: {2, 3},
    voters: {for (final p in ps.skip(2)) p.id},
    voted: {3},
    ballot: const ['Doktor Bolislav Zubić Treći od Međimurja', 'Zubo Zubić Najveći'],
    group: ps.take(2).toList(),
    entries: ent,
  );
}

JekaBoard _jeka(JekaStageView stage, int n) {
  final ps = _ps(n);
  final entries = [
    for (var i = 1; i < (n > 8 ? 15 : n); i++) JekaEntryView(ps[i], 'trag broj $i', n > 8 && i == 2, n > 8 ? 0 : 2), // a crossed clue at 4 players overflows the reveal by 3 px (already so before the line)
  ];
  return JekaBoard(
    stage: stage,
    number: 3,
    total: 8,
    guesser: ps[0],
    players: ps,
    totals: {for (final p in ps) p.id: 12},
    seconds: 45,
    secondsLeft: 22,
    answered: {2},
    clueCount: n - 1,
    host: ps[1],
    clues: ['pedala', 'sajla', 'vozač', 'bicikl'],
    reveal: JekaRevealData(word: 'Bicikl', guess: 'Biciklistička staza', right: false, guesserPoints: 0, entries: entries),
  );
}

Widget _results(int n) => EffectLayer(
      child: ResultsScreen(
        placements: [for (var i = 0; i < n; i++) Placement(i, i + 1, 8000 - i * 50, n - i)],
        players: _ps(n),
        label: Strings.gameQuiz('World Flags'),
      ),
    );

void main() {
  setUpAll(() => TestWidgetsFlutterBinding.ensureInitialized());

  for (final n in [4, 16]) {
    testWidgets('Fora: $n players, every stage', (t) => _scenes(t, {for (final s in ForaStageView.values) '${s.name} $n': ForaScreen(_fora(s, n))}));
    testWidgets('Jeka: $n players, every stage', (t) => _scenes(t, {for (final s in JekaStageView.values) '${s.name} $n': JekaScreen(_jeka(s, n))}));
  }
  for (final n in [3, 5, 8, 16]) {
    testWidgets('Results: $n players', (t) => _scenes(t, {'$n': _results(n)}));
  }
}
