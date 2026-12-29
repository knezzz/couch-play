import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> survey(int i, int percent) =>
    {'q': 'Koliko od 100 ljudi $i?', 'percent': percent, 'who': '100 Hrvata', 'year': 2025, 'source': 'YouGov'};

PostotakPack pack({int n = 12, int percent = 50}) =>
    PostotakPack.fromJson({'id': 't', 'title': 'T', 'surveys': [for (var i = 0; i < n; i++) survey(i, percent)]});

PostotakGame game(int players, {int percent = 50}) =>
    PostotakGame([for (var i = 1; i <= players; i++) i], pack(percent: percent), random: Random(1));

void main() {
  group('pack', () {
    Map<String, dynamic> good() => {'id': 't', 'title': 'T', 'surveys': [for (var i = 0; i < 12; i++) survey(i, 40)]};

    test('parses', () {
      final p = PostotakPack.fromJson(good());
      expect(p.surveys.length, 12);
      expect(p.surveys.first.percent, 40);
      expect(p.surveys.first.year, 2025);
    });

    test('rejects bad packs', () {
      void bad(void Function(Map<String, dynamic>) f) {
        final j = good();
        f(j);
        expect(() => PostotakPack.fromJson(j), throwsFormatException);
      }

      bad((j) => j.remove('id'));
      bad((j) => j['surveys'] = (j['surveys'] as List).take(11).toList());
      bad((j) => (j['surveys'] as List)[0]['percent'] = 101);
      bad((j) => (j['surveys'] as List)[0]['percent'] = -1);
      bad((j) => (j['surveys'] as List)[0]['percent'] = 40.5);
      bad((j) => (j['surveys'] as List)[0]['q'] = ' ');
      bad((j) => (j['surveys'] as List)[0]['who'] = '');
      bad((j) => (j['surveys'] as List)[0]['year'] = '2025');
      bad((j) => (j['surveys'] as List)[0]['source'] = '');
    });
  });

  group('rotation', () {
    test('each player sets once; 3 players = 3 rounds', () {
      final g = game(3);
      final setters = <int>[];
      while (!g.over) {
        setters.add(g.setter);
        g.next();
      }
      expect(setters.toSet(), {1, 2, 3});
      expect(setters.length, 3);
    });

    test('16 players stop at 12 rounds, nobody sets twice', () {
      final g = game(16);
      final setters = <int>[];
      while (!g.over) {
        setters.add(g.setter);
        g.next();
      }
      expect(setters.length, 12);
      expect(setters.toSet().length, 12);
    });

    test('a short pack caps the rounds, so every round has a survey', () {
      final p = PostotakPack('t', 'T', [for (var i = 0; i < 5; i++) PostotakSurvey('q$i', 50, 'w', 2025, 's')]);
      final g = PostotakGame([for (var i = 1; i <= 8; i++) i], p, random: Random(1));
      expect(g.total, 5);
    });

    test('2 or 17 players is refused', () {
      expect(() => game(2), throwsArgumentError);
      expect(() => game(17), throwsArgumentError);
    });
  });

  group('points', () {
    int setterGets(int said, int truth) {
      final g = game(3, percent: truth);
      final s = g.setter;
      expect(g.setValue(s, said), isTrue);
      return g.reveal().setterPoints;
    }

    test('setter bands 3/2/1 within 5/10/20', () {
      expect(setterGets(50, 50), 3);
      expect(setterGets(55, 50), 3);
      expect(setterGets(56, 50), 2);
      expect(setterGets(40, 50), 2);
      expect(setterGets(70, 50), 1);
      expect(setterGets(71, 50), 0);
    });

    test('others get 1 for the right direction', () {
      final g = game(3, percent: 80);
      final others = g.ids.where((i) => i != g.setter).toList();
      g.setValue(g.setter, 50); // truth is higher
      expect(g.guess(others[0], true), isTrue);
      expect(g.guess(others[1], false), isTrue);
      final r = g.reveal();
      expect(r.entries.firstWhere((e) => e.id == others[0]).points, 1);
      expect(r.entries.firstWhere((e) => e.id == others[1]).points, 0);
      expect(g.totals[others[0]], 1);
    });

    test('nobody else scores when the setter is within 2; 3 away they do', () {
      for (final c in [(52, 0), (48, 0), (47, 1)]) {
        final g = game(3, percent: 50);
        final o = g.ids.firstWhere((i) => i != g.setter);
        g.setValue(g.setter, c.$1);
        g.guess(o, c.$1 < 50);
        expect(g.reveal().entries.firstWhere((e) => e.id == o).points, c.$2, reason: '${c.$1}');
      }
    });
  });

  group('flow and timers', () {
    test('timers', () {
      expect(PostotakGame.setSeconds, 30);
      expect(PostotakGame.guessSeconds, 15);
    });

    test('only the setter sets, once, in 0-100', () {
      final g = game(3);
      final o = g.ids.firstWhere((i) => i != g.setter);
      expect(g.setValue(o, 10), isFalse);
      expect(g.setValue(g.setter, 101), isFalse);
      expect(g.setValue(g.setter, -1), isFalse);
      expect(g.guess(o, true), isFalse); // not guessing yet
      expect(g.setValue(g.setter, 10), isTrue);
      expect(g.setValue(g.setter, 20), isFalse);
      expect(g.phase, PostotakPhase.guessing);
      expect(g.guess(g.setter, true), isFalse);
      expect(g.guess(o, true), isTrue);
      expect(g.guess(o, false), isFalse);
      expect(g.guess(99, true), isFalse);
    });

    test('setter times out: nobody scores, no guessing', () {
      final g = game(3);
      g.timeoutSetting();
      expect(g.phase, PostotakPhase.revealed);
      final r = g.reveal();
      expect(r.setterValue, isNull);
      expect(r.setterPoints, 0);
      expect(g.totals.values.every((v) => v == 0), isTrue);
    });

    test('allGuessed ignores setter and absent players', () {
      final g = game(4);
      final os = g.ids.where((i) => i != g.setter).toList();
      g.setValue(g.setter, 10);
      g.setAway(os[2], true);
      g.guess(os[0], true);
      expect(g.allGuessed, isFalse);
      g.guess(os[1], true);
      expect(g.allGuessed, isTrue);
    });

    test('dropped guesser: no answer, 0, keeps points, back next round', () {
      final g = game(4, percent: 80);
      final os = g.ids.where((i) => i != g.setter).toList();
      g.setValue(g.setter, 10);
      g.setAway(os[0], true);
      expect(g.guess(os[0], true), isFalse);
      g.guess(os[1], true);
      final r = g.reveal();
      expect(r.entries.firstWhere((e) => e.id == os[0]).higher, isNull);
      expect(r.entries.firstWhere((e) => e.id == os[0]).points, 0);
      expect(g.totals[os[1]], 1);
      g.setAway(os[0], false);
      g.next();
      expect(g.phase, PostotakPhase.setting);
      expect(g.totals[os[1]], 1);
    });

    test('a dropped setter cannot set; timeout handles it', () {
      final g = game(3);
      g.setAway(g.setter, true);
      expect(g.setValue(g.setter, 10), isFalse);
    });

    test('scores only when over; all rounds played', () {
      final g = game(3, percent: 50);
      expect(g.sessionScores, isEmpty);
      while (!g.over) {
        g.setValue(g.setter, 50);
        g.reveal();
        g.next();
      }
      expect(g.sessionScores.values.every((v) => v == 3), isTrue);
    });
  });
}
