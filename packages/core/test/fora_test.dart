import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

ForaPack pack({int n = 24}) => ForaPack.fromJson({'id': 't', 'title': 'T', 'prompts': [for (var i = 0; i < n; i++) 'Prompt $i']});

ForaGame game(int players, {int rounds = 2, int seed = 1}) =>
    ForaGame([for (var i = 1; i <= players; i++) i], pack(), rounds: rounds, random: Random(seed));

/// Everybody writes, then closes writing.
void writeAll(ForaGame g, {Set<int> except = const {}}) {
  for (final id in g.ids) {
    if (!except.contains(id)) expect(g.answer(id, 'a$id'), isTrue);
  }
  g.closeWriting();
}

void main() {
  group('pack', () {
    test('parses; rejects bad packs', () {
      expect(pack().prompts.length, 24);
      for (final j in <Map<String, dynamic>>[
        {'title': 'T', 'prompts': []},
        {'id': 't', 'title': 'T', 'prompts': List.generate(23, (i) => 'p$i')},
        {'id': 't', 'title': 'T', 'prompts': [...List.generate(23, (i) => 'p$i'), ' ']},
        {'id': 't', 'title': 'T', 'prompts': [...List.generate(23, (i) => 'p$i'), 5]},
      ]) {
        expect(() => ForaPack.fromJson(j), throwsFormatException);
      }
    });
  });

  group('pairing', () {
    test('even counts pair up, odd counts make one trio; everyone once', () {
      for (final n in [4, 5, 6, 7, 16]) {
        final g = game(n);
        expect(g.groups.expand((x) => x).toList()..sort(), g.ids, reason: '$n');
        expect(g.groups.where((x) => x.length == 3).length, n.isOdd ? 1 : 0, reason: '$n');
        expect(g.groups.where((x) => x.length == 2).length, n.isOdd ? (n - 3) ~/ 2 : n ~/ 2, reason: '$n');
      }
    });

    test('each group has its own prompt', () {
      final g = game(8);
      expect({for (var i = 0; i < g.groups.length; i++) g.promptOf(i)}.length, 4);
    });

    test('3 players or 17 is refused (3 cannot vote: the trio has no voters)', () {
      expect(() => game(3), throwsArgumentError);
      expect(() => game(17), throwsArgumentError);
    });

    test('new pairs in round 2 when that is possible', () {
      for (var seed = 0; seed < 20; seed++) {
        final g = game(6, seed: seed);
        final first = {for (final x in g.groups) (x.toList()..sort()).join('-')};
        g.closeWriting(); // no answers: every group is skipped, so the round moves on
        expect(g.round, 2, reason: 'seed $seed');
        final second = {for (final x in g.groups) (x.toList()..sort()).join('-')};
        expect(first.intersection(second), isEmpty, reason: 'seed $seed');
      }
    });
  });

  group('writing', () {
    test('60 characters, once, not empty', () {
      final g = game(4);
      expect(g.answer(1, ''), isFalse);
      expect(g.answer(1, '   '), isFalse);
      expect(g.answer(1, 'x' * 61), isFalse);
      expect(g.answer(1, 'x' * 60), isTrue);
      expect(g.answer(1, 'y'), isFalse);
      expect(g.answer(99, 'y'), isFalse);
      expect(g.answered, {1});
    });

    test('timers', () {
      expect([ForaGame.writeSeconds, ForaGame.voteSeconds], [60, 15]);
    });

    test('allAnswered ignores players who are away', () {
      final g = game(4);
      g.setAway(4, true);
      for (final id in [1, 2, 3]) {
        g.answer(id, 'x');
      }
      expect(g.allAnswered, isTrue);
      expect(g.answer(4, 'late'), isFalse);
    });
  });

  group('voting', () {
    test('the pair does not vote; only others do; one vote each', () {
      final g = game(6);
      writeAll(g);
      expect(g.phase, ForaPhase.voting);
      final inPair = g.currentGroup;
      final others = g.ids.where((i) => !inPair.contains(i)).toList();
      expect(g.voters, others.toSet());
      expect(g.vote(inPair[0], 0), isFalse);
      expect(g.vote(others[0], 0), isTrue);
      expect(g.vote(others[0], 1), isFalse);
      expect(g.vote(others[1], 5), isFalse); // no such answer
      expect(g.allVoted, isFalse);
    });

    test('names stay hidden until the reveal', () {
      final g = game(4);
      writeAll(g);
      expect(g.ballot.length, 2);
      expect(g.ballot.every((t) => t.startsWith('a')), isTrue);
      expect(g.lastReveal, isNull);
    });

    test('points: 1 per vote; whole room for one answer +2', () {
      final g = game(6);
      writeAll(g);
      final voters = g.voters.toList();
      for (final v in voters) {
        g.vote(v, 0);
      }
      expect(g.allVoted, isTrue);
      final r = g.reveal();
      final win = r.entries.firstWhere((e) => e.votes == voters.length);
      expect(win.bonus, isTrue);
      expect(win.points, voters.length + 2);
      expect(r.entries.where((e) => e.votes == 0).single.points, 0);
      expect(g.totals[win.authorId], voters.length + 2);
    });

    test('a split room has no bonus', () {
      final g = game(6);
      writeAll(g);
      final v = g.voters.toList();
      g.vote(v[0], 0);
      for (final x in v.skip(1)) {
        g.vote(x, 1);
      }
      final r = g.reveal();
      expect(r.entries.any((e) => e.bonus), isFalse);
      expect(r.entries.map((e) => e.points).reduce((a, b) => a + b), v.length);
    });

    test('whole room means every voter present at the end; absent voters do not count against', () {
      final g = game(6);
      writeAll(g);
      final v = g.voters.toList();
      g.setAway(v[0], true);
      for (final x in v.skip(1)) {
        g.vote(x, 0);
      }
      expect(g.allVoted, isTrue);
      final r = g.reveal();
      expect(r.entries.firstWhere((e) => e.votes == v.length - 1).bonus, isTrue);
      expect(r.noVote, contains(v[0]));
    });

    test('one voter alone never earns the room bonus (needs 2 voters)', () {
      final g = game(6);
      writeAll(g);
      final v = g.voters.toList();
      for (final x in v.skip(1)) {
        g.setAway(x, true);
      }
      g.vote(v[0], 0);
      expect(g.reveal().entries.any((e) => e.bonus), isFalse);
    });

    test('trio: three answers on the ballot, the room is the others', () {
      final g = game(5);
      writeAll(g);
      var sawTrio = false;
      while (g.phase != ForaPhase.over && g.round == 1) {
        if (g.currentGroup.length == 3) {
          sawTrio = true;
          expect(g.ballot.length, 3);
          expect(g.voters.length, 2);
          for (final v in g.voters) {
            g.vote(v, 2);
          }
          expect(g.reveal().entries.firstWhere((e) => e.votes == 2).bonus, isTrue);
        } else {
          for (final v in g.voters) {
            g.vote(v, 0);
          }
          g.reveal();
        }
        g.next();
      }
      expect(sawTrio, isTrue);
    });
  });

  group('drop-outs', () {
    test('a player with no answer: their group is skipped if under two answers', () {
      final g = game(4);
      final lone = g.groups.first;
      writeAll(g, except: {lone[1]});
      expect(g.currentGroup, isNot(lone), reason: 'one answer is nothing to vote on');
      expect(g.totals[lone[0]], 0);
    });

    test('a trio with two answers still votes on those two', () {
      final g = game(5);
      final trio = g.groups.firstWhere((x) => x.length == 3);
      writeAll(g, except: {trio[0]});
      while (g.currentGroup != trio) {
        for (final v in g.voters) {
          g.vote(v, 0);
        }
        g.reveal();
        g.next();
      }
      expect(g.ballot.length, 2);
    });
  });

  test('what a phone needs for a reload: its group, answer and vote', () {
    final g = game(4);
    final id = g.groups.first.first;
    expect(g.groupOf(id), 0);
    expect(g.answerOf(id), isNull);
    g.answer(id, 'moj');
    expect(g.answerOf(id), 'moj');
    writeAll(g, except: {id});
    final v = g.voters.first;
    expect(g.voteOf(v), isNull);
    g.vote(v, 1);
    expect(g.voteOf(v), 1);
  });

  group('whole game', () {
    test('2 rounds then over; points only when over', () {
      final g = game(4);
      expect(g.sessionScores, isEmpty);
      while (!g.over) {
        if (g.phase == ForaPhase.writing) {
          writeAll(g);
        } else {
          for (final v in g.voters) {
            g.vote(v, 0);
          }
          g.reveal();
          g.next();
        }
      }
      expect(g.round, 2);
      expect(g.sessionScores.values.fold(0, (a, b) => a + b), greaterThan(0));
    });

    test('rounds 2 or 3 as asked', () {
      final g = game(4, rounds: 3);
      expect(g.rounds, 3);
    });
  });
}
