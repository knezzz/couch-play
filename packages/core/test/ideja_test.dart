import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

final problems = IdejaProblemPack('p', 'P', [for (var i = 0; i < 60; i++) 'Problem $i.']);
final words = IdejaWordPack('w', 'W', [for (var i = 0; i < 150; i++) 'rijec$i']);

IdejaGame game(int n, {int krugovi = 1, int seed = 1, IdejaWordPack? w}) => IdejaGame(
    [for (var i = 1; i <= n; i++) i], problems, w ?? words,
    krugovi: krugovi, random: Random(seed));

/// Thinking over, every pitch heard.
void pitchAll(IdejaGame g) {
  g.closeThinking();
  while (g.phase == IdejaPhase.pitching) {
    g.startPitch();
    g.endPitch();
  }
}

/// Every cheque to a different idea (biggest to the first pitched), confirmed.
void invest(IdejaGame g) {
  final ids = [for (final i in g.ideas) i.id];
  for (var i = 0; i < g.cheques.length; i++) {
    expect(g.place(g.investor, g.cheques[i], ids[i]), isTrue);
  }
  expect(g.confirm(g.investor), isTrue);
}

void playRound(IdejaGame g) {
  pitchAll(g);
  invest(g);
  g.next();
}

void main() {
  group('packs', () {
    Map<String, dynamic> json(String key, List<Object?> list) => {'id': 'x', 'title': 'T', key: list};
    List<String> texts(int n) => [for (var i = 0; i < n; i++) 't$i'];

    test('parse the content formats', () {
      final p = IdejaProblemPack.fromJson(json('problems', [' Nema struje. ', ...texts(59)]));
      expect([p.id, p.title, p.problems.length, p.problems.first], ['x', 'T', 60, 'Nema struje.']);
      final w = IdejaWordPack.fromJson(json('words', texts(150)));
      expect([w.id, w.title, w.words.length], ['x', 'T', 150]);
    });

    test('reject bad shapes, empty or repeated entries and too few', () {
      for (final (key, min, parse) in <(String, int, Object Function(Map<String, dynamic>))>[
        ('problems', 60, IdejaProblemPack.fromJson),
        ('words', 150, IdejaWordPack.fromJson),
      ]) {
        for (final bad in <Map<String, dynamic>>[
          {'id': 'x', key: texts(min)},
          {'id': 'x', 'title': 'T'},
          json(key, texts(min - 1)),
          json(key, [...texts(min), '  ']),
          json(key, [...texts(min), 5]),
          json(key, [...texts(min), 'T0']),
        ]) {
          expect(() => parse(bad), throwsA(isA<FormatException>()), reason: '$key $bad');
        }
      }
    });

    test('ticked packs merge, repeats dropped; one pack is returned as it is', () {
      final a = IdejaWordPack('a', 'A', ['Balon', 'baka']);
      final b = IdejaWordPack('b', 'B', ['BALON', 'sir']);
      expect(unionIdejaWords('u', 'U', [a, b]).words, ['Balon', 'baka', 'sir']);
      expect(unionIdejaWords('u', 'U', [a]), same(a));
      final p = IdejaProblemPack('a', 'A', ['Kiša pada.']);
      final q = IdejaProblemPack('b', 'B', ['kiša  pada.', 'Vruće je.']);
      expect(unionIdejaProblems('u', 'U', [p, q]).problems, ['Kiša pada.', 'Vruće je.']);
      expect(unionIdejaProblems('u', 'U', [p]), same(p));
    });
  });

  group('investors', () {
    test('3 to 8 players', () {
      expect(() => game(2), throwsArgumentError);
      expect(game(8).investorOrder, hasLength(8));
      expect(() => game(9), throwsArgumentError);
    });

    test('everyone invests once per krug, in a seeded random order', () {
      for (final krugovi in [1, 2]) {
        final g = game(5, krugovi: krugovi);
        expect(g.investorOrder.toSet(), {1, 2, 3, 4, 5});
        expect(g.total, 5 * krugovi);
        final seen = <int>[];
        while (g.phase != IdejaPhase.over) {
          expect(g.number, seen.length + 1);
          seen.add(g.investor);
          pitchAll(g);
          invest(g);
          expect(g.nextInvestor, seen.length < g.total ? g.investorOrder[seen.length % 5] : null);
          g.next();
        }
        expect(seen, [for (var k = 0; k < krugovi; k++) ...g.investorOrder]);
      }
      expect({for (var s = 0; s < 20; s++) game(5, seed: s).investorOrder.join()}.length, greaterThan(5));
    });

    test('the investor does not pitch and gets no words', () {
      final g = game(4);
      expect(g.pitchers, [for (final id in g.ids) if (id != g.investor) id]);
      expect(g.cardOf(g.investor), isNull);
      expect(g.submit(g.investor, 'ne'), isFalse);
    });
  });

  group('thinking', () {
    test('the same seed deals the same game', () {
      List<Object> trace(int seed) {
        final g = game(4, seed: seed);
        final out = <Object>[];
        while (g.phase != IdejaPhase.over) {
          out.add([g.investor, g.problem, for (final id in g.pitchers) g.cardOf(id)!.words.join('+')]);
          g.closeThinking();
          out.add(g.pitchOrder);
          while (g.phase == IdejaPhase.pitching) {
            g.startPitch();
            g.endPitch();
          }
          invest(g);
          g.next();
        }
        return out;
      }

      expect(trace(7), trace(7));
      expect(trace(7), isNot(trace(8)));
    });

    test('no problem twice; all words in a round differ; none returns to the same player', () {
      final g = game(8, krugovi: 2);
      final seenProblems = <String>{};
      final seenWords = <int, Set<String>>{};
      while (g.phase != IdejaPhase.over) {
        expect(seenProblems.add(g.problem), isTrue);
        final round = <String>{};
        for (final id in g.pitchers) {
          for (final w in g.cardOf(id)!.words) {
            expect(round.add(w), isTrue, reason: 'two players hold $w');
            expect(seenWords.putIfAbsent(id, () => {}).add(w), isTrue, reason: '$id had $w before');
          }
        }
        playRound(g);
      }
      expect(seenProblems.length, 16);
    });

    test('one swap of one word per player per game, before sending', () {
      final g = game(3);
      final a = g.pitchers[0], b = g.pitchers[1];
      final before = g.cardOf(a)!.words;
      final others = g.cardOf(b)!.words;
      expect(g.canSwap(a), isTrue);
      expect(g.swap(a, 2), isFalse);
      expect(g.swap(g.investor, 0), isFalse);
      expect(g.swap(a, 1), isTrue);
      final after = g.cardOf(a)!.words;
      expect(after[0], before[0]);
      expect([...before, ...others], isNot(contains(after[1])));
      expect(g.canSwap(a), isFalse);
      expect(g.swap(a, 0), isFalse);
      expect(g.submit(b, 'Ideja'), isTrue);
      expect(g.swap(b, 0), isFalse, reason: 'already sent');
      // still used up in the next round
      playRound(g);
      if (g.pitchers.contains(a)) expect(g.canSwap(a), isFalse);
    });

    test('an idea name is trimmed, 1-40 characters, sent once; thinking can end early', () {
      final g = game(3);
      final a = g.pitchers[0], b = g.pitchers[1];
      expect(g.submit(a, '   '), isFalse);
      expect(g.submit(a, 'x' * 41), isFalse);
      expect(g.submit(99, 'x'), isFalse);
      expect(g.submit(a, '  ${'č' * 40}  '), isTrue);
      expect(g.submit(a, 'drugo'), isFalse);
      expect(g.cardOf(a)!.name, 'č' * 40);
      expect(g.sent, {a});
      expect(g.allSent, isFalse);
      expect(g.submit(b, 'B'), isTrue);
      expect(g.allSent, isTrue);
    });

    test('a pitcher who sent nothing pitches as "(bez imena)"', () {
      final g = game(3);
      g.closeThinking();
      g.startPitch();
      expect(g.ideas.single.name, '(bez imena)');
      expect(g.submit(g.pitchers.last, 'kasno'), isFalse);
    });
  });

  group('privacy', () {
    test('nothing about an idea is released before that pitcher\'s own pitch', () {
      final g = game(5);
      for (final id in g.pitchers) {
        g.submit(id, 'ideja $id');
      }
      expect(g.ideas, isEmpty);
      expect(g.pitcher, isNull);
      g.closeThinking();
      expect(g.ideas, isEmpty, reason: 'the first "Sljedeći" screen');
      final order = g.pitchOrder;
      expect(order.toSet(), g.pitchers.toSet());
      for (var i = 0; i < order.length; i++) {
        expect(g.upNext, order[i]);
        expect(g.ideaOf(order[i]), isNull);
        g.startPitch();
        expect(g.pitcher, order[i]);
        expect([for (final x in g.ideas) x.id], order.sublist(0, i + 1));
        expect(g.ideaOf(order[i])!.name, 'ideja ${order[i]}');
        expect(g.ideaOf(order[i])!.words, g.cardOf(order[i])!.words);
        g.endPitch();
        expect(g.pitcher, isNull);
      }
      expect(g.phase, IdejaPhase.investing);
    });

    test('only the pitcher can end their own pitch early', () {
      final g = game(3);
      g.closeThinking();
      g.startPitch();
      final p = g.pitcher!;
      expect(g.endPitch(by: g.investor), isFalse);
      expect(g.pitcher, p);
      expect(g.endPitch(by: p), isTrue);
      expect(g.endPitch(by: p), isFalse);
    });
  });

  group('investing', () {
    test('cheques are 3/2/1, or 3/1 with two pitchers', () {
      expect(game(3).cheques, [3, 1]);
      expect(game(4).cheques, [3, 2, 1]);
      expect(game(8).cheques, [3, 2, 1]);
    });

    test('each cheque to a different idea, movable until Potvrdi', () {
      final g = game(5);
      pitchAll(g);
      final [a, b, c, d] = [for (final i in g.ideas) i.id];
      final inv = g.investor;
      expect(g.place(a, 3, b), isFalse, reason: 'not the investor');
      expect(g.place(inv, 4, a), isFalse);
      expect(g.place(inv, 3, inv), isFalse);
      expect(g.place(inv, 3, a), isTrue);
      expect(g.place(inv, 2, b), isTrue);
      expect(g.confirm(inv), isFalse, reason: 'one cheque still in hand');
      expect(g.place(inv, 3, c), isTrue);
      expect(g.placed, {3: c, 2: b});
      // onto an idea that has one: the old cheque comes back to the hand
      expect(g.place(inv, 1, c), isTrue);
      expect(g.placed, {2: b, 1: c});
      expect(g.place(inv, 3, d), isTrue);
      expect(g.confirm(a), isFalse);
      expect(g.confirm(inv), isTrue);
      expect(g.phase, IdejaPhase.reveal);
      expect(g.awards, {a: 0, b: 2, c: 1, d: 3});
      expect(g.revealOrder, [(1, c), (2, b), (3, d)], reason: 'smallest first');
      expect(g.totals, {inv: 0, a: 0, b: 2, c: 1, d: 3});
      expect(g.place(inv, 3, a), isFalse);
      expect(g.confirm(inv), isFalse);
    });

    test('totals add up over the game; ties share a place', () {
      final g = game(3);
      final want = {1: 0, 2: 0, 3: 0};
      expect(g.sessionScores, isEmpty);
      while (g.phase != IdejaPhase.over) {
        pitchAll(g);
        invest(g);
        g.awards.forEach((id, m) => want[id] = want[id]! + m);
        g.next();
      }
      expect(g.sessionScores, want);
      expect(want.values.reduce((a, b) => a + b), 12);
      final places = placementPoints(g.sessionScores);
      expect(places.first.place, 1);
    });

    test('next only moves on from the reveal', () {
      final g = game(3);
      expect(g.next(), isFalse);
      pitchAll(g);
      expect(g.next(), isFalse);
      invest(g);
      expect(g.next(), isTrue);
      expect(g.number, 2);
      expect(g.phase, IdejaPhase.thinking);
      expect([g.ideas, g.placed, g.sent], [isEmpty, isEmpty, isEmpty]);
    });
  });

  group('drop-outs', () {
    test('a pitcher who is gone is not waited for, is skipped and gets nothing', () {
      final g = game(4);
      final [a, b, c] = g.pitchers;
      g.setAway(a, true);
      expect(g.submit(a, 'x'), isFalse);
      g.submit(b, 'B');
      g.submit(c, 'C');
      expect(g.allSent, isTrue);
      pitchAll(g);
      expect([for (final i in g.ideas) i.id], unorderedEquals([b, c]));
      expect(g.ideaOf(a), isNull);
      expect(g.cheques, [3, 1]);
      expect(g.place(g.investor, 3, a), isFalse);
      invest(g);
      expect(g.totals[a], 0);
    });

    test('back before their turn, they pitch; a pitch already under way stays', () {
      final g = game(4);
      g.closeThinking();
      final [first, second, _] = g.pitchOrder;
      g.setAway(second, true);
      g.startPitch();
      g.setAway(first, true);
      expect(g.pitcher, first, reason: 'a locked phone must not cut a spoken pitch');
      g.setAway(second, false);
      g.endPitch();
      expect(g.upNext, second);
      g.startPitch();
      expect(g.ideaOf(second), isNotNull);
      expect(g.ideaOf(first), isNotNull);
    });

    test('with one idea there is one cheque; with none, straight to an empty reveal', () {
      final g = game(3);
      final [a, b] = g.pitchers;
      g.setAway(a, true);
      pitchAll(g);
      expect(g.cheques, [3]);
      invest(g);
      expect(g.totals[b], 3);

      final h = game(3);
      for (final id in h.pitchers) {
        h.setAway(id, true);
      }
      h.closeThinking();
      expect(h.upNext, isNull);
      h.startPitch();
      expect(h.phase, IdejaPhase.reveal);
      expect(h.revealOrder, isEmpty);
      expect(h.skipped, isFalse);
    });

    test('an investor who drops out skips the round, in any step before the reveal', () {
      for (final steps in <void Function(IdejaGame)>[
        (_) {},
        (g) => g
          ..closeThinking()
          ..startPitch(),
        pitchAll,
      ]) {
        final g = game(4);
        steps(g);
        final gone = g.investor;
        g.setAway(gone, true);
        expect(g.phase, IdejaPhase.reveal);
        expect(g.skipped, isTrue);
        expect(g.pitcher, isNull);
        expect(g.revealOrder, isEmpty);
        expect(g.totals.values, everyElement(0));
        g.setAway(gone, false);
        expect(g.phase, IdejaPhase.reveal);
        g.next();
        expect(g.skipped, isFalse);
        expect(g.investor, g.investorOrder[1]);
      }
    });

    test('an investor who is already gone is passed over, and the game can end that way', () {
      final g = game(3);
      final order = g.investorOrder;
      g.setAway(order[1], true);
      pitchAll(g);
      invest(g);
      expect(g.nextInvestor, order[2]);
      g.next();
      expect(g.investor, order[2]);
      expect(g.number, 3);
      pitchAll(g);
      expect(g.phase, IdejaPhase.investing);
      invest(g);
      expect(g.nextInvestor, isNull);
      g.next();
      expect(g.phase, IdejaPhase.over);
      expect(g.sessionScores.keys, unorderedEquals([1, 2, 3]));
    });
  });
}
