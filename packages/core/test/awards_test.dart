import 'dart:io';
import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

AwardStats stats(Map<String, Map<int, int>> m) => m;

void main() {
  group('pickAwards', () {
    test('the best player per counter, in the order of the list', () {
      final a = pickAwards(
          GameKind.koliko,
          stats({
            'exact': {1: 1, 2: 3},
            'closest': {1: 5, 3: 2}
          }),
          {});
      expect(a, [const Award('koliko-exact', 2, 3), const Award('koliko-closest', 1, 5)]);
    });

    test('nothing for 0 or for a missing counter; a game without awards gives none', () {
      expect(
          pickAwards(
              GameKind.koliko,
              stats({
                'exact': {1: 0},
              }),
              {}),
          isEmpty);
      expect(pickAwards(GameKind.koliko, {}, {}), isEmpty);
      expect(
          pickAwards(
              GameKind.quiz,
              stats({
                'exact': {1: 4}
              }),
              {}),
          isEmpty);
    });

    test('nobody gets two: the next best takes the second award', () {
      final a = pickAwards(
          GameKind.blef,
          stats({
            'truth': {1: 4, 2: 3},
            'fooled': {1: 9, 2: 1}
          }),
          {});
      expect(a, [const Award('blef-truth', 1, 4), const Award('blef-fooled', 2, 1)]);
    });

    test('a player who is the best at everything gets one award; the other is left out if nobody else counts', () {
      final a = pickAwards(
          GameKind.blef,
          stats({
            'truth': {1: 4},
            'fooled': {1: 9}
          }),
          {});
      expect(a, [const Award('blef-truth', 1, 4)]);
    });

    test('a tie goes to the higher game score, then the lower player id', () {
      final s = stats({
        'exact': {1: 2, 2: 2, 3: 2}
      });
      expect(pickAwards(GameKind.koliko, s, {1: 10, 2: 30, 3: 30}).single.playerId, 2);
      expect(pickAwards(GameKind.koliko, s, {}).single.playerId, 1);
    });

    test('at most 3', () {
      final a = pickAwards(
          GameKind.koliko,
          stats({
            'exact': {1: 1},
            'closest': {2: 1}
          }),
          {},
          max: 1);
      expect(a.length, 1);
    });
  });

  group('the games keep the numbers', () {
    test('Koliko: closest answers and exact hits', () {
      final g = KolikoGame([1, 2, 3], KolikoPack('p', 'P', [for (var i = 0; i < 15; i++) KolikoQuestion('q$i', 100, 'm', null, 's')]),
          questions: 3, random: Random(1));
      for (var q = 0; q < 3; q++) {
        g.answer(1, 100); // exact, closest
        g.answer(2, 90);
        g.answer(3, 130);
        g.reveal();
        g.next();
      }
      final s = g.awardStats;
      expect(s['exact'], {1: 3});
      expect(s['closest'], {1: 3});
      expect(pickAwards(GameKind.koliko, s, g.totals).map((a) => a.id), ['koliko-exact']);
    });

    test('Blef: truths found and players fooled', () {
      final g = BlefGame([1, 2, 3], BlefPack('p', 'P', [for (var i = 0; i < 12; i++) BlefQuestion('q$i?', 'Istina $i', 's')]),
          questions: 1, random: Random(1));
      for (final id in g.ids) {
        g.submitFake(id, 'laž $id');
      }
      g.closeWriting();
      final truth = g.entries.indexWhere((e) => e.isTruth);
      final fake3 = g.entries.indexWhere((e) => e.writers.contains(3));
      g.pick(1, truth);
      g.pick(2, fake3);
      g.pick(3, truth);
      g.reveal();
      expect(g.awardStats['truth'], {1: 1, 3: 1});
      expect(g.awardStats['fooled'], {3: 1});
    });

    test('Postotak: right directions and setter points', () {
      final g = PostotakGame([1, 2, 3], PostotakPack('p', 'P', [for (var i = 0; i < 12; i++) PostotakSurvey('q', 80, 'w', 2025, 's')]),
          random: Random(1));
      final s = g.setter, others = [1, 2, 3].where((i) => i != s).toList();
      g.setValue(s, 50); // truth 80: 30 away, the setter scores 0; higher is right
      g.guess(others[0], true);
      g.guess(others[1], false);
      g.reveal();
      expect(g.awardStats['right'], {others[0]: 1});
      expect(g.awardStats['setter'], isEmpty);
      g.next();
      g.setValue(g.setter, 80); // exact: 3 for the setter
      g.reveal();
      expect(g.awardStats['setter'], {g.setter: 3});
    });

    test('Fora: votes received and answers the whole room chose', () {
      final g = ForaGame([1, 2, 3, 4], ForaPack('p', 'P', [for (var i = 0; i < 24; i++) 'Prompt $i']), rounds: 2, random: Random(1));
      for (final id in g.ids) {
        g.answer(id, 'a$id');
      }
      g.closeWriting();
      for (final v in g.voters) {
        g.vote(v, 0); // both voters pick the first answer: the whole room
      }
      final r = g.reveal();
      final winner = r.entries.firstWhere((e) => e.votes == 2).authorId;
      expect(g.awardStats['votes'], {winner: 2});
      expect(g.awardStats['room'], {winner: 1});
      expect(pickAwards(GameKind.fora, g.awardStats, g.totals).single.id, 'fora-room');
    });

    test('Skala: guesses within 5 and points as the giver', () {
      final g = SkalaGame([1, 2, 3, 4], SkalaPack('p', 'P', [for (var i = 0; i < 12; i++) SkalaScale('l$i', 'r$i')]), random: Random(1));
      g.sendClue(g.giver, 'trag');
      g.startGuessing();
      final t = g.targetFor(g.giver)!;
      final gs = [1, 2, 3, 4].where((i) => i != g.giver).toList();
      g.sendGuess(gs[0], t); // within 5
      g.sendGuess(gs[1], (t + 30).clamp(0, 100)); // far
      g.sendGuess(gs[2], (t - 8).clamp(0, 100)); // within 10
      g.reveal();
      expect(g.awardStats['bullseye'], {gs[0]: 1});
      expect(g.awardStats['giver']!.keys, {g.giver});
      expect(pickAwards(GameKind.skala, g.awardStats, g.totals).map((a) => a.id), contains('skala-bullseye'));
    });

    test('Jeka: words guessed and clues that led to them', () {
      final g = JekaGame([1, 2, 3, 4], JekaPack('p', 'P', [for (var i = 0; i < 12; i++) 'Riječ$i']), hostId: 1, random: Random(1));
      final w = [1, 2, 3, 4].where((i) => i != g.guesser).toList();
      g.clue(w[0], 'a');
      g.clue(w[1], 'b');
      g.clue(w[2], 'b'); // matches w[1]: both crossed
      g.closeClues();
      g.closeCancelling();
      g.guess(g.guesser, g.word);
      g.reveal();
      expect(g.awardStats['guess'], {g.guesser: 1});
      expect(g.awardStats['trail'], {w[0]: 1});
    });
  });

  test('Results carry the awards over the wire, and an older one without them decodes', () {
    const r = Results([Placement(1, 1, 5, 3)], awards: [Award('koliko-exact', 1, 2)]);
    expect(Message.decode(r.encode()), r);
    expect((Message.decode(r.encode()) as Results).awards.single.name, 'Snajper');
    expect((Message.decode(r.encode()) as Results).awards.single.reason, 'Točnih pogodaka: 2');
    final old = Message.decode('{"type":"results","placements":[]}') as Results;
    expect(old.awards, isEmpty);
    expect(const Results([]).encode(), isNot(contains('awards')));
    const unknown = Award('nova-nagrada', 1, 4);
    expect([unknown.name, unknown.reason], ['nova-nagrada', '4']);
  });

  test('the wording file for the PM lists every award', () {
    final md = File('../../docs/awards-wording.md').readAsStringSync();
    for (final d in [for (final l in awardDefs.values) ...l]) {
      expect(md, contains(d.id), reason: d.id);
      expect(md, contains(d.name), reason: d.id);
      expect(md, contains(d.reason), reason: d.id);
    }
    final ids = [for (final l in awardDefs.values) ...l.map((d) => d.id)];
    expect(ids.toSet().length, ids.length, reason: 'award ids are unique');
  });
}
