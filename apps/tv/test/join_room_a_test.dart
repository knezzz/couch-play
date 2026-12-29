import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/ui/koliko/koliko_screen.dart';
import 'package:tv/ui/join_corner.dart';
import 'package:tv/ui/tkobi/tkobi_screen.dart';
import 'package:tv/session/session.dart' show Phase;

import 'corner_room.dart';

const _names = ['Ana-Marija', 'Marko', 'Iva', 'Luka', 'Petra', 'Josip', 'Mia', 'Ivo', 'Katarina', 'Tomislav', 'Zrinka', 'Dominik', 'Lucija', 'Matija', 'Ivana', 'Stjepan'];
List<PlayerInfo> _players(int n) => [for (var i = 0; i < n; i++) PlayerInfo(i, _names[i], i, true, 0, character: characterIds[i % characterIds.length])];

const _q = 'Koje je godine u Zagrebu otvoren prvi javni park za sve građane koji su tada živjeli u gradu i okolici?';

/// Collects what the corner covers, per scene, so one failing scene does not hide the others.
Future<void> _scenes(WidgetTester t, Map<String, Widget> scenes) async {
  await t.runAsync(loadFonts);
  final found = <String>[];
  for (final e in scenes.entries) {
    for (final l in await coveredByCorner(t, e.value)) {
      found.add('[${e.key}] $l');
    }
  }
  expect(found, isEmpty, reason: 'the join corner covers play:\n${found.join('\n')}');
}

// Blef and Ideja have no room under the corner (see joinCornerFits); Koliko and Tko bi? have it up to 4 players.
void main() {
  setUpAll(() => TestWidgetsFlutterBinding.ensureInitialized());

  test('the rule agrees with what these tests cover', () {
    expect(joinCornerFits(Phase.koliko, 4), isTrue);
    expect(joinCornerFits(Phase.tkobi, 4), isTrue);
    expect(joinCornerFits(Phase.koliko, 5), isFalse);
    expect(joinCornerFits(Phase.blef, 4), isFalse);
    expect(joinCornerFits(Phase.ideja, 4), isFalse);
  });

  testWidgets('Tko bi?: ask', (t) async {
    await _scenes(t, {
      for (final n in [3, 4])
        'ask $n': TkobiScreen(TkobiBoard(number: 3, total: 10, prompt: 'Tko će se najvjerojatnije prvi naspavati na kauču usred glasne zabave?', players: _players(n), votedCount: n ~/ 2, secondsLeft: 10, seconds: 15)),
    });
  });

  testWidgets('Tko bi?: reveal', (t) async {
    await _scenes(t, {
      for (final n in [3, 4])
        'reveal $n': TkobiScreen(TkobiBoard(
            number: 3,
            total: 10,
            prompt: 'Tko će se najvjerojatnije prvi naspavati na kauču usred glasne zabave?',
            players: _players(n),
            votedCount: n,
            secondsLeft: 0,
            seconds: 15,
            rows: [for (final p in _players(n)) TkobiRow(p, p.id < 2 ? 3 : p.id % 3, p.id < 2)])),
    });
  });

  testWidgets('Koliko: ask', (t) async {
    await _scenes(t, {
      for (final n in [3, 4])
        for (final unit in ['m', ''])
          'ask $n unit "$unit"': KolikoScreen(KolikoBoard(number: 3, total: 10, question: _q, unit: unit, players: _players(n), answered: {for (var i = 0; i < n; i += 2) i}, secondsLeft: 20, seconds: 30)),
    });
  });

  testWidgets('Koliko: reveal', (t) async {
    final scenes = <String, Widget>{};
    for (final n in [3, 4]) {
      final ps = _players(n);
      scenes['reveal $n'] = KolikoScreen(KolikoBoard(
          number: 3,
          total: 10,
          question: _q,
          unit: 'm',
          players: ps,
          answered: {for (var i = 1; i < n; i++) i},
          secondsLeft: 0,
          seconds: 30,
          answer: 2864,
          rows: [for (final p in ps) KolikoRow(p, p.id == 0 ? null : 1500.0 + p.id * 120, p.id == 0 ? null : p.id, p.id == 0 ? 0 : 1000 - 50 * p.id, p.id == 1, 2500 + 100 * p.id)]));
    }
    await t.runAsync(loadFonts);
    final found = <String>[];
    for (final e in scenes.entries) {
      // the line animation runs 3 s: look at its end state (coveredByCorner pumps only 600 ms per size).
      for (final l in await coveredByCorner(t, e.value)) {
        found.add('[${e.key}] $l');
      }
    }
    expect(found, isEmpty, reason: 'the join corner covers play:\n${found.join('\n')}');
  });
}
