import 'dart:math';

import 'package:core/src/skala.dart';
import 'package:flutter_test/flutter_test.dart';

SkalaPack pack([int n = 14]) => SkalaPack('p', 'Paket', [for (var i = 0; i < n; i++) SkalaScale('l$i', 'r$i')]);

SkalaGame game(int n, {int seed = 1, SkalaPack? p}) =>
    SkalaGame([for (var i = 1; i <= n; i++) i], p ?? pack(), random: Random(seed));

/// Sends a clue from the giver and opens the guessing.
void clue(SkalaGame g, [String text = 'toplo']) {
  expect(g.sendClue(g.giver, text), SkalaClueResult.ok);
  g.startGuessing();
}

/// A guess [off] away from the target (the test reads it through the giver's view).
int near(SkalaGame g, int off) => g.targetFor(g.giver)! + off;

void main() {
  group('pack', () {
    Map<String, dynamic> p(List<Object?> scales) => {'id': 'x', 'title': 'T', 'scales': scales};

    test('parses the content format', () {
      final k = SkalaPack.fromJson(p([
        {'left': ' Hladno ', 'right': 'Vruće'},
        {'left': 'Staro', 'right': 'Novo'},
      ]));
      expect([k.id, k.title, k.scales.length], ['x', 'T', 2]);
      expect([k.scales[0].left, k.scales[0].right], ['Hladno', 'Vruće']);
    });

    test('throws FormatException for bad input', () {
      for (final bad in <Map<String, dynamic>>[
        {'title': 'T', 'scales': []},
        {'id': 'x', 'scales': []},
        {'id': 'x', 'title': 'T'},
        p([]),
        p(['Hladno']),
        p([{'left': 'a'}]),
        p([{'left': 'a', 'right': ''}]),
        p([{'left': ' ', 'right': 'b'}]),
        p([{'left': 'a', 'right': 'a'}]),
        p([{'left': 1, 'right': 'b'}]),
      ]) {
        expect(() => SkalaPack.fromJson(bad), throwsFormatException, reason: '$bad');
      }
    });
  });

  group('rotation', () {
    test('3-16 players only', () {
      expect(() => game(2), throwsArgumentError);
      expect(() => game(17), throwsArgumentError);
      expect(game(3).total, 3);
    });

    test('everyone gives a clue once; at most 12 rounds', () {
      final g = game(5);
      final givers = <int>[];
      while (!g.over) {
        givers.add(g.giver);
        g.endClue();
        g.next();
      }
      expect(givers.toSet().length, 5);
      expect(givers.length, 5);

      final big = game(16);
      expect(big.total, 12);
      final seen = <int>{};
      while (!big.over) {
        seen.add(big.giver);
        big.next();
      }
      expect(seen.length, 12);
    });

    test('a small pack caps the rounds', () {
      expect(game(8, p: pack(3)).total, 3);
    });

    test('same seed, same game; scales are not repeated', () {
      final a = game(6), b = game(6);
      expect(a.giver, b.giver);
      expect(a.scale.left, b.scale.left);
      final lefts = <String>{};
      while (!a.over) {
        lefts.add(a.scale.left);
        a.next();
      }
      expect(lefts.length, 6);
    });
  });

  group('clue', () {
    test('only the giver, trimmed, 1-30 characters, once', () {
      final g = game(4);
      final other = g.ids.firstWhere((i) => i != g.giver);
      expect(g.sendClue(other, 'x'), SkalaClueResult.notGiver);
      expect(g.sendClue(g.giver, '   '), SkalaClueResult.empty);
      expect(g.sendClue(g.giver, 'č' * 31), SkalaClueResult.tooLong);
      expect(g.sendClue(g.giver, '  ${'č' * 30} '), SkalaClueResult.ok);
      expect(g.clue, 'č' * 30);
      expect(g.sendClue(g.giver, 'drugo'), SkalaClueResult.alreadySent);
    });

    test('a clue with any digit is refused; number words are fine', () {
      final g = game(4);
      for (final bad in ['3', 'oko 50', 'a1b', '٣']) {
        expect(g.sendClue(g.giver, bad), SkalaClueResult.hasDigit, reason: bad);
      }
      expect(g.clue, '');
      expect(g.sendClue(g.giver, 'pedeset'), SkalaClueResult.ok);
    });

    test('the target is 5-95 and only the giver sees it', () {
      for (var seed = 0; seed < 200; seed++) {
        final g = game(3, seed: seed);
        final t = g.targetFor(g.giver)!;
        expect(t, inInclusiveRange(5, 95));
        for (final id in g.ids.where((i) => i != g.giver)) {
          expect(g.targetFor(id), isNull);
        }
      }
    });

    test('the clue is public; guessing needs a clue', () {
      final g = game(4);
      g.startGuessing();
      expect(g.phase, SkalaPhase.clue);
      clue(g);
      expect(g.phase, SkalaPhase.guess);
      expect(g.clue, 'toplo');
    });

    test('no clue in time: the round scores nothing and shows the target', () {
      final g = game(4);
      final t = g.targetFor(g.giver)!;
      g.endClue();
      expect(g.phase, SkalaPhase.reveal);
      expect(g.lastReveal!.target, t);
      expect(g.lastReveal!.noClue, isTrue);
      expect(g.totals.values.every((v) => v == 0), isTrue);
      for (final id in g.ids) {
        expect(g.sendGuess(id, 50), isFalse);
      }
    });
  });

  group('guesses', () {
    test('giver cannot guess; first guess counts; 0-100 whole numbers', () {
      final g = game(4);
      clue(g);
      final o = g.ids.where((i) => i != g.giver).toList();
      expect(g.sendGuess(g.giver, 50), isFalse);
      expect(g.sendGuess(o[0], -1), isFalse);
      expect(g.sendGuess(o[0], 101), isFalse);
      expect(g.sendGuess(o[0], 40), isTrue);
      expect(g.sendGuess(o[0], 60), isFalse);
      expect(g.sent, {o[0]});
    });

    test('guesses cannot be sent before the clue or after the reveal', () {
      final g = game(4);
      final o = g.ids.firstWhere((i) => i != g.giver);
      expect(g.sendGuess(o, 50), isFalse);
      clue(g);
      g.reveal();
      expect(g.sendGuess(o, 50), isFalse);
    });

    test('where a guess is stays private until the reveal', () {
      final g = game(4);
      clue(g);
      final o = g.ids.firstWhere((i) => i != g.giver);
      g.sendGuess(o, 40);
      expect(g.guessOf(o), isNull);
      g.reveal();
      expect(g.guessOf(o), 40);
      for (final id in g.ids) {
        expect(g.targetFor(id), g.lastReveal!.target);
      }
    });

    test('allGuessed when every present guesser has sent', () {
      final g = game(4);
      clue(g);
      final o = g.ids.where((i) => i != g.giver).toList();
      expect(g.allGuessed, isFalse);
      o.take(2).forEach((i) => g.sendGuess(i, 50));
      expect(g.allGuessed, isFalse);
      g.sendGuess(o[2], 50);
      expect(g.allGuessed, isTrue);
    });
  });

  group('points', () {
    int pts(SkalaGame g, int id) =>
        id == g.giver ? g.lastReveal!.giverPoints : g.lastReveal!.entries.firstWhere((e) => e.id == id).points;

    test('3 within 5, 2 within 10, 1 within 15, else 0 (limits count)', () {
      final g = game(8);
      clue(g);
      final o = g.ids.where((i) => i != g.giver).toList();
      final offs = [0, 5, 6, 10, 11, 15, 16];
      // Targets 5-95: stay on the scale by guessing below or above.
      final sign = g.targetFor(g.giver)! + 16 <= 100 ? 1 : -1;
      for (var i = 0; i < offs.length; i++) {
        g.sendGuess(o[i], near(g, sign * offs[i]));
      }
      g.reveal();
      expect([for (final id in o) pts(g, id)], [3, 3, 2, 2, 1, 1, 0]);
    });

    test('the giver gets the average of the guessers, .5 rounds up', () {
      final g = game(3); // two guessers
      clue(g);
      final o = g.ids.where((i) => i != g.giver).toList();
      g.sendGuess(o[0], near(g, 0)); // 3
      g.sendGuess(o[1], near(g, 99)); // off the scale: not valid
      g.sendGuess(o[1], g.targetFor(g.giver)! > 50 ? 0 : 100); // 0
      g.reveal();
      expect(pts(g, o[0]), 3);
      expect(pts(g, o[1]), 0);
      expect(pts(g, g.giver), 2); // 1.5 -> 2
      expect(g.totals[g.giver], 2);
    });

    test('a guesser who sent nothing counts as 0 in the average', () {
      final g = game(4); // three guessers
      clue(g);
      final o = g.ids.where((i) => i != g.giver).toList();
      g.sendGuess(o[0], near(g, 0)); // 3, others nothing: 3/3 = 1
      g.reveal();
      expect(pts(g, g.giver), 1);
      expect(g.lastReveal!.entries.where((e) => e.guess == null).length, 2);
    });

    test('1.4 rounds down', () {
      final g = game(6); // five guessers: 3+2+1+1+0 = 7 / 5 = 1.4
      clue(g);
      final o = g.ids.where((i) => i != g.giver).toList();
      final s = g.targetFor(g.giver)! + 15 <= 100 ? 1 : -1;
      for (final e in [[0, 0], [1, 7], [2, 12], [3, 15], [4, 40]]) {
        g.sendGuess(o[e[0]], (near(g, 0) + s * e[1]).clamp(0, 100).toInt());
      }
      g.reveal();
      expect(pts(g, g.giver), 1);
    });

    test('reveal is idempotent and scores once', () {
      final g = game(3);
      clue(g);
      final o = g.ids.firstWhere((i) => i != g.giver);
      g.sendGuess(o, near(g, 0));
      final r = g.reveal();
      expect(g.reveal(), same(r));
      expect(g.totals[o], 3);
    });
  });

  group('dropping out', () {
    test('a guesser who leaves is not waited for and scores 0', () {
      final g = game(4);
      clue(g);
      final o = g.ids.where((i) => i != g.giver).toList();
      g.sendGuess(o[0], near(g, 0));
      g.sendGuess(o[1], near(g, 0));
      g.setAway(o[2], true);
      expect(g.allGuessed, isTrue);
      g.reveal();
      expect(g.totals[o[2]], 0);
      expect(g.totals[g.giver], 3); // average over the two who played
    });

    test('coming back while the step is open puts them in again; next round too', () {
      final g = game(4);
      clue(g);
      final o = g.ids.where((i) => i != g.giver).toList();
      g.setAway(o[0], true);
      g.setAway(o[0], false);
      expect(g.sendGuess(o[0], near(g, 0)), isTrue);
      g.reveal();
      g.setAway(o[1], true);
      g.next();
      g.setAway(o[1], false);
      expect(g.away, isEmpty);
    });

    test('a giver who is away when the clue time ends gets no round', () {
      final g = game(4);
      g.setAway(g.giver, true);
      g.endClue();
      expect(g.lastReveal!.noClue, isTrue);
    });

    test('unknown ids are ignored', () {
      final g = game(3);
      g.setAway(99, true);
      expect(g.away, isEmpty);
      expect(g.sendGuess(99, 50), isFalse);
    });
  });

  group('game end', () {
    test('sessionScores are empty until over, then the totals', () {
      final g = game(3);
      expect(g.sessionScores, isEmpty);
      while (!g.over) {
        clue(g);
        for (final id in g.ids.where((i) => i != g.giver)) {
          g.sendGuess(id, near(g, 0));
        }
        g.next(); // reveals first
      }
      expect(g.sessionScores, g.totals);
      // Everyone was a perfect guesser twice (3 each) and the giver once (3).
      expect(g.sessionScores.values, everyElement(9));
    });

    test('timers and limits', () {
      expect([skalaClueSeconds, skalaGuessSeconds, skalaClueMax], [45, 30, 30]);
    });
  });
}
