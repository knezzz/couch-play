import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

JekaPack pack({List<String>? words}) =>
    JekaPack.fromJson({'id': 't', 'title': 'T', 'words': words ?? [for (var i = 0; i < 12; i++) 'Riječ$i']});

JekaGame game(int players, {int host = 1, List<String>? words, int seed = 1}) =>
    JekaGame([for (var i = 1; i <= players; i++) i], pack(words: words), hostId: host, random: Random(seed));

List<int> writers(JekaGame g) => g.ids.where((i) => i != g.guesser).toList();

/// Everyone but the guesser writes the given clues in order.
void clues(JekaGame g, List<String> cs) {
  final w = writers(g);
  for (var i = 0; i < cs.length; i++) {
    expect(g.clue(w[i], cs[i]), isTrue, reason: cs[i]);
  }
}

void main() {
  group('pack', () {
    test('parses; rejects bad packs', () {
      expect(pack().words.length, 12);
      for (final j in <Map<String, dynamic>>[
        {'title': 'T', 'words': []},
        {'id': 't', 'title': 'T', 'words': List.generate(11, (i) => 'w$i')},
        {'id': 't', 'title': 'T', 'words': [...List.generate(11, (i) => 'w$i'), ' ']},
        {'id': 't', 'title': 'T', 'words': [...List.generate(11, (i) => 'w$i'), 3]},
      ]) {
        expect(() => JekaPack.fromJson(j), throwsFormatException);
      }
    });
  });

  group('rotation', () {
    test('each player guesses once; 16 players stop at 12 rounds', () {
      for (final n in [4, 16]) {
        final g = game(n);
        final seen = <int>[];
        while (!g.over) {
          seen.add(g.guesser);
          g.closeClues();
          if (g.phase == JekaPhase.cancelling) g.closeCancelling();
          if (g.phase == JekaPhase.guess) g.closeGuess();
          g.next();
        }
        expect(seen.length, n == 16 ? 12 : 4);
        expect(seen.toSet().length, seen.length);
      }
    });

    test('3 or 17 players is refused', () {
      expect(() => game(3), throwsArgumentError);
      expect(() => game(17), throwsArgumentError);
    });
  });

  group('clues', () {
    test('everyone but the guesser, once, 1-20 characters', () {
      final g = game(4);
      final w = writers(g);
      expect(g.clue(g.guesser, 'x'), isFalse);
      expect(g.clue(w[0], ''), isFalse);
      expect(g.clue(w[0], 'x' * 21), isFalse);
      expect(g.clue(w[0], 'x' * 20), isTrue);
      expect(g.clue(w[0], 'y'), isFalse);
      expect(g.clue(99, 'y'), isFalse);
      expect(g.written, {w[0]});
    });

    test('timers', () {
      expect([JekaGame.clueSeconds, JekaGame.crossSeconds, JekaGame.guessSeconds], [45, 15, 30]);
    });

    test('allWritten ignores players who are away', () {
      final g = game(4);
      final w = writers(g);
      g.setAway(w[2], true);
      g.clue(w[0], 'a');
      g.clue(w[1], 'b');
      expect(g.allWritten, isTrue);
      expect(g.clue(w[2], 'late'), isFalse);
    });
  });

  group('automatic cancelling', () {
    test('matching ignores case, spaces and diacritics (č ć đ š ž)', () {
      final g = game(9);
      clues(g, ['Čaša', 'CASA', ' casa ', 'Ćup', 'cup', 'Đak', 'šuma', 'ŽUTO']);
      g.closeClues();
      // casa x3 and cup x2 are gone; đak, šuma and žuto survive alone
      expect(g.survivors.map((s) => s.$2).toSet(), {'Đak', 'šuma', 'ŽUTO'});
    });

    test('a group of three or more is all crossed out', () {
      final g = game(6);
      clues(g, ['kuća', 'KUĆA', 'kuca', 'kuca', 'pas']);
      g.closeClues();
      expect(g.survivors.map((s) => s.$2), ['pas']);
    });

    test('a pair is crossed out too, both of them', () {
      final g = game(5);
      clues(g, ['a', 'A', 'b', 'c']);
      g.closeClues();
      expect(g.survivors.map((s) => s.$2).toSet(), {'b', 'c'});
    });
  });

  group('a clue equal to the secret word', () {
    test('the phone check refuses it with the same matching, and empty or long clues', () {
      for (final c in ['Jabuka', ' jabuka ', 'JABUKA']) {
        expect(jekaClueProblem(c, 'jabuka'), 'To je tajna riječ', reason: c);
      }
      expect(jekaClueProblem('Čaša', 'casa'), 'To je tajna riječ');
      expect(jekaClueProblem('voće', 'jabuka'), isNull);
      expect(jekaClueProblem('  ', 'jabuka'), isNotNull);
      expect(jekaClueProblem('x' * 21, 'jabuka'), isNotNull);
      expect(jekaClueProblem('x' * 20, 'jabuka'), isNull);
    });

    test('one that slips through is crossed out and scores nothing', () {
      final g = game(5);
      final w = writers(g);
      clues(g, [g.word.toUpperCase(), 'voće', 'drvo', 'crveno']);
      g.closeClues();
      expect(g.survivors.map((s) => s.$2), ['voće', 'drvo', 'crveno']);
      g.closeCancelling();
      g.guess(g.guesser, g.word);
      g.reveal();
      expect(g.totals[w[0]], 0);
      expect(g.totals[w[1]], 1);
    });
  });

  group('the checker', () {
    test('the host checks; when the host guesses, the next player does', () {
      for (var seed = 0; seed < 30; seed++) {
        final g = game(5, host: 2, seed: seed);
        if (g.guesser == 2) {
          expect(g.checker, 3, reason: 'seed $seed');
        } else {
          expect(g.checker, 2, reason: 'seed $seed');
        }
      }
      final last = JekaGame([1, 2, 3, 4], pack(), hostId: 4, random: Random(3));
      expect(last.checker, last.guesser == 4 ? 1 : 4);
    });

    test('crossing out two near-matches removes both; only the checker, only survivors, only in that step', () {
      final g = game(6);
      final w = writers(g);
      clues(g, ['kuća', 'kuce', 'pas', 'psić', 'x']);
      expect(g.crossOut(g.checker, w[0], w[1]), isFalse, reason: 'not the cancelling step yet');
      g.closeClues();
      final c = g.checker;
      final other = g.ids.firstWhere((i) => i != c);
      expect(g.crossOut(other, w[0], w[1]), isFalse);
      expect(g.crossOut(c, w[0], w[0]), isFalse);
      expect(g.crossOut(c, w[0], g.guesser), isFalse);
      expect(g.crossOut(c, w[0], w[1]), isTrue);
      expect(g.crossOut(c, w[0], w[2]), isFalse, reason: 'w0 is already crossed out');
      expect(g.survivors.map((s) => s.$2).toSet(), {'pas', 'psić', 'x'});
    });

    test('a checker who is away: the step has nobody to wait for', () {
      final g = game(5);
      clues(g, ['a', 'b', 'c', 'd']);
      g.closeClues();
      g.setAway(g.checker, true);
      expect(g.crossOut(g.checker, writers(g)[0], writers(g)[1]), isFalse);
      expect(g.checkerGone, isTrue);
    });
  });

  group('guessing and points', () {
    test('right guess: guesser +2, each surviving clue +1; same matching as the clues', () {
      final g = game(5, words: [for (var i = 0; i < 12; i++) 'Šećer$i']);
      final w = writers(g);
      clues(g, ['slatko', 'bijeli', 'kava', 'x']);
      g.closeClues();
      g.closeCancelling();
      expect(g.phase, JekaPhase.guess);
      expect(g.guess(w[0], 'secer${g.word.substring(5)}'), isFalse, reason: 'not the guesser');
      expect(g.guess(g.guesser, ' ŠEĆER${g.word.substring(5)} '), isTrue);
      expect(g.guess(g.guesser, 'again'), isFalse);
      final r = g.reveal();
      expect(r.right, isTrue);
      expect(g.totals[g.guesser], 2);
      for (final id in w) {
        expect(g.totals[id], 1);
      }
      expect(r.guess, isNotNull);
    });

    test('only surviving clues earn a point', () {
      final g = game(5);
      final w = writers(g);
      clues(g, ['a', 'A', 'b', 'c']);
      g.closeClues();
      g.closeCancelling();
      g.guess(g.guesser, g.word);
      g.reveal();
      expect([for (final id in w) g.totals[id]], [0, 0, 1, 1]);
      expect(g.totals[g.guesser], 2);
    });

    test('wrong or no guess: nobody scores', () {
      final g = game(5);
      clues(g, ['a', 'b', 'c', 'd']);
      g.closeClues();
      g.closeCancelling();
      g.guess(g.guesser, 'pogrešno');
      expect(g.reveal().right, isFalse);
      expect(g.totals.values.every((v) => v == 0), isTrue);
      g.next();
      clues(g, ['a', 'b', 'c', 'd']);
      g.closeClues();
      g.closeCancelling();
      g.closeGuess();
      expect(g.reveal().guess, isNull);
      expect(g.totals.values.every((v) => v == 0), isTrue);
    });

    test('no surviving clue: the guess step is skipped, nobody scores', () {
      final g = game(5);
      clues(g, ['a', 'A', 'b', 'B']);
      g.closeClues();
      expect(g.survivors, isEmpty);
      expect(g.phase, JekaPhase.revealed);
      expect(g.lastReveal!.right, isFalse);
    });

    test('a guesser who is away has no guess', () {
      final g = game(5);
      clues(g, ['a', 'b', 'c', 'd']);
      g.closeClues();
      g.closeCancelling();
      g.setAway(g.guesser, true);
      expect(g.guess(g.guesser, g.word), isFalse);
    });

    test('1-40 characters', () {
      final g = game(5);
      clues(g, ['a', 'b', 'c', 'd']);
      g.closeClues();
      g.closeCancelling();
      expect(g.guess(g.guesser, ''), isFalse);
      expect(g.guess(g.guesser, 'x' * 41), isFalse);
    });
  });

  test('a phone can be told its own clue and the guess for a reload', () {
    final g = game(5);
    final w = writers(g);
    g.clue(w[0], 'moj');
    expect(g.clueOf(w[0]), 'moj');
    expect(g.clueOf(w[1]), isNull);
    clues(g, ['x']..clear());
    expect(g.guessOf, isNull);
  });

  test('scores only when over', () {
    final g = game(4);
    expect(g.sessionScores, isEmpty);
    while (!g.over) {
      clues(g, ['a', 'b', 'c']);
      g.closeClues();
      g.closeCancelling();
      g.guess(g.guesser, g.word);
      g.reveal();
      g.next();
    }
    expect(g.sessionScores[1], 2 + 3); // guessed once (+2), clued in 3 rounds (+1 each)
  });
}
